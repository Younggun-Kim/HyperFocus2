import Foundation
import Testing
@testable import WidgetShared

struct FocusWidgetStateTests {
    private let now = Date(timeIntervalSince1970: 1_000)
    private let session = FocusWidgetSession(id: "1", goal: "Read", totalSeconds: 1_500)

    @Test func 끝나는_시각_전에는_카운트다운_그대로다() {
        let state = FocusWidgetState.countingDown(session, endDate: now.addingTimeInterval(60))
        #expect(state.resolved(at: now) == state)
        #expect(state.transitionDates(after: now) == [now.addingTimeInterval(60), now.addingTimeInterval(65)])
    }

    @Test func 끝나는_시각이_지나면_완료가_되고_조금_뒤_준비로_돌아간다() {
        let state = FocusWidgetState.countingDown(session, endDate: now)
        #expect(state.resolved(at: now.addingTimeInterval(1)) == .completed(at: now))
        #expect(state.resolved(at: now.addingTimeInterval(5)) == .ready)
    }

    @Test func 완료는_잠깐_보이고_준비로_돌아간다() {
        let state = FocusWidgetState.completed(at: now)
        #expect(state.resolved(at: now.addingTimeInterval(4)) == state)
        #expect(state.resolved(at: now.addingTimeInterval(5)) == .ready)
        #expect(state.transitionDates(after: now) == [now.addingTimeInterval(5)])
    }

    @Test func 멈춘_세션은_시간이_지나도_그대로다() {
        let state = FocusWidgetState.paused(session, remainingSeconds: 30)
        #expect(state.resolved(at: now.addingTimeInterval(10_000)) == state)
        #expect(state.transitionDates(after: now).isEmpty)
    }
}

struct FocusWidgetStoreTests {
    private func makeStore() -> FocusWidgetStore {
        let suite = "FocusWidgetStoreTests.\(UUID().uuidString)"
        return FocusWidgetStore(defaults: UserDefaults(suiteName: suite)!)
    }

    @Test func 남긴_값이_없으면_준비_상태와_기본_시작값이다() {
        let store = makeStore()
        #expect(store.state == .ready)
        #expect(store.quickStart == FocusQuickStart(goal: nil, durationSeconds: 1_500))
    }

    @Test func 남긴_상태와_시작값을_다시_읽는다() {
        let store = makeStore()
        let session = FocusWidgetSession(id: "1", goal: nil, totalSeconds: 300)
        let state = FocusWidgetState.paused(session, remainingSeconds: 120)
        store.save(state)
        store.save(FocusQuickStart(goal: "Write", durationSeconds: 300))
        #expect(store.state == state)
        #expect(store.quickStart == FocusQuickStart(goal: "Write", durationSeconds: 300))
    }
}

/// 원본 앱이 App Group에 남긴 값을 옮기는 `FocusWidgetStore.migrateLegacyValues()`.
struct FocusWidgetStoreLegacyTests {
    private let defaults = UserDefaults(suiteName: "FocusWidgetStoreLegacyTests.\(UUID().uuidString)")!
    private var store: FocusWidgetStore { FocusWidgetStore(defaults: defaults) }
    private static let legacyKeys = [
        "widgetLastSessionParams", "widgetSessionState", "widgetSessionEndDate", "widgetSessionTitle",
    ]

    private func setLegacyQuickStart(name: String, durationSeconds: Int) {
        let json = #"{"name":"\#(name)","durationSeconds":\#(durationSeconds),"inputMethod":"CHIP"}"#
        defaults.set(Data(json.utf8), forKey: "widgetLastSessionParams")
    }

    @Test func 마지막으로_시작한_목표와_시간을_옮기고_옛_키를_모두_지운다() {
        setLegacyQuickStart(name: "Write essay", durationSeconds: 3_000)
        defaults.set(Data("{}".utf8), forKey: "widgetSessionState")
        defaults.set(Date(), forKey: "widgetSessionEndDate")
        defaults.set("Write essay", forKey: "widgetSessionTitle")

        store.migrateLegacyValues()

        #expect(store.quickStart == FocusQuickStart(goal: "Write essay", durationSeconds: 3_000))
        for key in Self.legacyKeys {
            #expect(defaults.object(forKey: key) == nil)
        }
    }

    @Test func 빈_목표는_목표_없이_옮긴다() {
        setLegacyQuickStart(name: "  ", durationSeconds: 600)

        store.migrateLegacyValues()

        #expect(store.quickStart == FocusQuickStart(goal: nil, durationSeconds: 600))
    }

    @Test func 새_키에_값이_있으면_그대로_둔다() {
        store.save(FocusQuickStart(goal: "Read", durationSeconds: 300))
        setLegacyQuickStart(name: "Write essay", durationSeconds: 3_000)

        store.migrateLegacyValues()

        #expect(store.quickStart == FocusQuickStart(goal: "Read", durationSeconds: 300))
        #expect(defaults.object(forKey: "widgetLastSessionParams") == nil)
    }

    @Test func 읽지_못하거나_시간이_0이면_옮기지_않고_지운다() {
        defaults.set(Data(#"{"name":"Read"}"#.utf8), forKey: "widgetLastSessionParams")
        store.migrateLegacyValues()
        #expect(defaults.data(forKey: "focusWidget.quickStart.v1") == nil)
        #expect(defaults.object(forKey: "widgetLastSessionParams") == nil)

        setLegacyQuickStart(name: "Read", durationSeconds: 0)
        store.migrateLegacyValues()
        #expect(defaults.data(forKey: "focusWidget.quickStart.v1") == nil)
    }
}

struct FocusDeepLinkTests {
    @Test func 주소를_읽고_다시_만든다() {
        #expect(FocusDeepLink(url: URL(string: "hyperfocus://focus/start")!) == .start)
        #expect(FocusDeepLink(url: FocusDeepLink.detail.url) == .detail)
    }

    @Test func 모르는_주소는_읽지_않는다() {
        #expect(FocusDeepLink(url: URL(string: "hyperfocus://focus/unknown")!) == nil)
        #expect(FocusDeepLink(url: URL(string: "https://focus/start")!) == nil)
    }
}
