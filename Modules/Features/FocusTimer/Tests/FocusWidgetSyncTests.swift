import ComposableArchitecture
import Domain
import Foundation
import Testing
import WidgetShared
@testable import FocusTimer

private enum Fixture {
    static let startedAt = Date(timeIntervalSince1970: 1_770_339_600)
    /// 5분짜리 세션
    static let session = FocusSession(id: "session-1", goal: "Reading", targetDurationSeconds: 300, startedAt: startedAt)
    static let widgetSession = FocusWidgetSession(id: "session-1", goal: "Reading", totalSeconds: 300)
}

/// 집중 화면과 홈이 위젯·Live Activity에 알리는 상태. 화면 상태는 다른 테스트가 보므로 여기서는 알린 값만 본다.
@MainActor
struct FocusWidgetSyncTests {
    private let clock = TestClock()
    private let now = LockIsolated(Fixture.startedAt)
    private let states = LockIsolated<[FocusWidgetState]>([])

    private func makeDetailStore(
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FocusSessionDetailFeature> {
        let store = TestStore(initialState: FocusSessionDetailFeature.State(session: Fixture.session)) {
            FocusSessionDetailFeature()
        } withDependencies: { [clock, now, states] in
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.stubFocusSessionDetail()
            $0.focusWidget = .recording(to: states)
            dependencies(&$0)
        }
        store.exhaustivity = .off
        return store
    }

    private func advance(seconds: Int) async {
        now.withValue { $0.addTimeInterval(TimeInterval(seconds)) }
        await clock.advance(by: .seconds(seconds))
    }

    @Test func 타이머를_시작하고_멈추면_카운트다운과_멈춤을_알린다() async {
        let store = makeDetailStore()

        await store.send(.view(.task))
        await advance(seconds: 100)
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(states.value == [
            .countingDown(Fixture.widgetSession, endDate: Fixture.startedAt.addingTimeInterval(300)),
            .paused(Fixture.widgetSession, remainingSeconds: 200),
        ])
    }

    @Test func 시간이_다_되면_완료를_알리고_세션을_끝내면_준비로_돌린다() async {
        let store = makeDetailStore {
            $0.completeFocusSessionUseCase.execute = { _, _ in .success(.recorded(accepted: true)) }
        }

        await store.send(.view(.task))
        await advance(seconds: 300)
        await store.send(.view(.finishTapped))
        await store.receive(\.delegate.completed)
        await store.finish()

        #expect(states.value == [
            .countingDown(Fixture.widgetSession, endDate: Fixture.startedAt.addingTimeInterval(300)),
            .completed(at: Fixture.startedAt.addingTimeInterval(300)),
            .ready,
        ])
    }

    @Test func 세션을_그만두면_준비로_돌린다() async {
        let store = makeDetailStore {
            $0.abandonFocusSessionUseCase.execute = { _, _ in .success(()) }
        }

        await store.send(.view(.abandonReasonTapped(.allCases[0])))
        await store.receive(\.delegate.abandoned)

        #expect(states.value == [.ready])
    }

    // MARK: - 빠른 시작

    private func makeHomeStore(
        initialState: FocusHomeFeature.State = .init(),
        quickStart: FocusQuickStart = FocusQuickStart(),
        remembered: LockIsolated<[FocusQuickStart]> = LockIsolated([]),
        start: @escaping @Sendable (FocusSessionStart) -> Result<FocusSession, DomainError>
    ) -> TestStoreOf<FocusHomeFeature> {
        TestStore(initialState: initialState) {
            FocusHomeFeature()
        } withDependencies: {
            $0.startFocusSessionUseCase.execute = { start($0).map { StartedFocusSession(session: $0) } }
            $0.focusWidget = FocusWidgetClient(
                update: { _ in },
                rememberQuickStart: { value in remembered.withValue { $0.append(value) } },
                quickStart: { quickStart }
            )
        }
    }

    @Test func 빠른_시작은_마지막으로_쓴_목표와_시간으로_시작하고_그_값을_다시_남긴다() async {
        let received = LockIsolated<FocusSessionStart?>(nil)
        let remembered = LockIsolated<[FocusQuickStart]>([])
        let store = makeHomeStore(
            quickStart: FocusQuickStart(goal: "Reading", durationSeconds: 300),
            remembered: remembered
        ) { request in
            received.setValue(request)
            return .success(Fixture.session)
        }

        await store.send(.quickStartRequested) {
            $0.isStarting = true
        }
        await store.receive(\.effect.startResponse.success) {
            $0.isStarting = false
            $0.startedSession = Fixture.session
        }
        await store.receive(\.delegate.sessionStarted, Fixture.session)
        await store.finish()

        #expect(received.value == FocusSessionStart(goal: "Reading", targetDurationSeconds: 300))
        #expect(remembered.value == [FocusQuickStart(goal: "Reading", durationSeconds: 300)])
    }

    @Test func 한_번도_시작하지_않았으면_목표_없이_25분으로_시작한다() async {
        let received = LockIsolated<FocusSessionStart?>(nil)
        let store = makeHomeStore { request in
            received.setValue(request)
            return .failure(.unknown)
        }
        store.exhaustivity = .off

        await store.send(.quickStartRequested)
        await store.receive(\.effect.startResponse.failure)

        #expect(received.value == FocusSessionStart(goal: "", targetDurationSeconds: 1_500))
    }

    @Test func 이미_시작한_세션이_있으면_빠른_시작을_받지_않는다() async {
        var state = FocusHomeFeature.State()
        state.startedSession = Fixture.session
        let store = makeHomeStore(initialState: state) { _ in
            Issue.record("시작하면 안 된다")
            return .failure(.unknown)
        }

        await store.send(.quickStartRequested)
    }
}
