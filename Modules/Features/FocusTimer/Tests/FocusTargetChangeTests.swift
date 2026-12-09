import Analytics
import ComposableArchitecture
import Domain
import Foundation
import Testing
import WidgetShared
@testable import FocusTimer

private enum Fixture {
    static let startedAt = Date(timeIntervalSince1970: 1_770_339_600)
    /// 25분짜리 세션
    static let session = FocusSession(
        id: "session-1",
        goal: "Reading",
        targetDurationSeconds: 1500,
        startedAt: startedAt
    )
    static let fiveMinutes = FocusDuration(seconds: 300)
    static let hour = FocusDuration(seconds: 3600)
}

/// 집중 화면에서 목표 시간을 다시 고른다.
@MainActor
struct FocusTargetChangeTests {
    private let now = LockIsolated(Fixture.startedAt)
    private let events = LockIsolated<[AnalyticsEvent]>([])
    private let requests = LockIsolated<[Int]>([])

    private func makeStore(
        _ state: FocusSessionDetailFeature.State,
        change: @escaping @Sendable () async -> Result<Void, DomainError> = { .success(()) },
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FocusSessionDetailFeature> {
        TestStore(initialState: state) {
            FocusSessionDetailFeature()
        } withDependencies: { [now, events, requests] in
            $0.continuousClock = TestClock()
            $0.date = DateGenerator { now.value }
            $0.stubFocusSessionDetail()
            $0.changeFocusTargetUseCase.execute = { _, seconds in
                requests.withValue { $0.append(seconds) }
                return await change()
            }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
            dependencies(&$0)
        }
    }

    /// `elapsed`초만큼 집중한 상태
    private func state(elapsed: Int, isRunning: Bool) -> FocusSessionDetailFeature.State {
        var state = FocusSessionDetailFeature.State(session: Fixture.session)
        state.remainingSeconds = 1500 - elapsed
        if isRunning {
            state.endDate = now.value.addingTimeInterval(TimeInterval(1500 - elapsed))
        }
        return state
    }

    // MARK: - 시트

    @Test func 목표_시간을_누르면_고르는_시트를_연다() async {
        let store = makeStore(state(elapsed: 120, isRunning: true))

        await store.send(.view(.targetTapped)) {
            $0.sheet = .targetPicker
        }
    }

    @Test func 목표_시간이_없는_세션은_시트를_열지_않는다() async {
        var session = Fixture.session
        session.targetDurationSeconds = nil
        let store = makeStore(FocusSessionDetailFeature.State(session: session))

        await store.send(.view(.targetTapped))
    }

    @Test func 완주를_보고한_세션은_시트를_열지_않는다() async {
        var state = state(elapsed: 1500, isRunning: false)
        state.hasReportedTimerFinish = true
        let store = makeStore(state)

        await store.send(.view(.targetTapped))
    }

    @Test func 집중한_시간에_여유를_더한_것보다_짧은_시간은_고를_수_없다() {
        #expect(state(elapsed: 270, isRunning: true).minimumTargetSeconds == 300)
        #expect(state(elapsed: 271, isRunning: true).minimumTargetSeconds == 301)
    }

    // MARK: - 바꾸기

    @Test func 도는_중에_고르면_집중한_시간은_두고_목표와_남은_시간과_끝나는_시각을_옮긴다() async {
        var state = state(elapsed: 120, isRunning: true)
        state.sheet = .targetPicker
        let widget = LockIsolated<[FocusWidgetState]>([])
        let store = makeStore(state, dependencies: {
            $0.focusWidget = .recording(to: widget)
        })

        await store.send(.view(.targetDurationTapped(Fixture.hour))) {
            $0.sheet = nil
            $0.isChangingTarget = true
            $0.session.targetDurationSeconds = 3600
            $0.totalSeconds = 3600
            $0.remainingSeconds = 3480
            $0.endDate = Fixture.startedAt.addingTimeInterval(3480)
        }
        await store.receive(\.effect.changeTargetResponse) {
            $0.isChangingTarget = false
        }

        #expect(store.state.elapsedSeconds == 120)
        #expect(requests.value == [3600])
        let session = FocusWidgetSession(id: "session-1", goal: "Reading", totalSeconds: 3600)
        #expect(widget.value == [.countingDown(session, endDate: Fixture.startedAt.addingTimeInterval(3480))])
    }

    @Test func 멈춘_중에도_바꾼다() async {
        var state = state(elapsed: 120, isRunning: false)
        state.sheet = .targetPicker
        let store = makeStore(state)

        await store.send(.view(.targetDurationTapped(Fixture.fiveMinutes))) {
            $0.sheet = nil
            $0.isChangingTarget = true
            $0.session.targetDurationSeconds = 300
            $0.totalSeconds = 300
            $0.remainingSeconds = 180
        }
        await store.receive(\.effect.changeTargetResponse) {
            $0.isChangingTarget = false
        }

        #expect(requests.value == [300])
    }

    @Test func 지금_목표와_같은_시간을_고르면_시트만_닫는다() async {
        var state = state(elapsed: 120, isRunning: true)
        state.sheet = .targetPicker
        let store = makeStore(state)

        await store.send(.view(.targetDurationTapped(FocusDuration(seconds: 1500)))) {
            $0.sheet = nil
        }

        #expect(requests.value.isEmpty)
        #expect(events.value.isEmpty)
    }

    @Test func 여유보다_짧은_시간은_보내지_않고_알린다() async {
        var state = state(elapsed: 271, isRunning: false)
        state.sheet = .targetPicker
        let store = makeStore(state)

        await store.send(.view(.targetDurationTapped(Fixture.fiveMinutes))) {
            $0.sheet = nil
            $0.toast = FocusSessionDetailFeature.Message.targetNeedsHeadroom
        }

        #expect(requests.value.isEmpty)
    }

    @Test func 응답을_기다리는_동안에는_다시_바꾸지_않는다() async {
        let gate = AsyncStream<Void>.makeStream()
        let store = makeStore(state(elapsed: 120, isRunning: false)) {
            for await _ in gate.stream { break }
            return .success(())
        }

        await store.send(.view(.targetDurationTapped(Fixture.hour))) {
            $0.isChangingTarget = true
            $0.session.targetDurationSeconds = 3600
            $0.totalSeconds = 3600
            $0.remainingSeconds = 3480
        }
        await store.send(.view(.targetDurationTapped(Fixture.fiveMinutes)))
        await store.send(.view(.targetTapped))
        gate.continuation.yield()
        await store.receive(\.effect.changeTargetResponse) {
            $0.isChangingTarget = false
        }

        #expect(requests.value == [3600])
    }

    // MARK: - 실패

    @Test(arguments: [
        (DomainError.notFound, FocusSessionDetailFeature.Message.targetChangeFailed),
        (DomainError.offline, FocusSessionDetailFeature.Message.targetChangeFailed),
        (DomainError.invalid(statusCode: 400), FocusSessionDetailFeature.Message.targetChangeRefused),
    ])
    func 실패하면_바꾸기_전으로_되돌리고_알린다(error: DomainError, message: String) async {
        let store = makeStore(state(elapsed: 120, isRunning: true)) { .failure(error) }

        await store.send(.view(.targetDurationTapped(Fixture.hour))) {
            $0.isChangingTarget = true
            $0.session.targetDurationSeconds = 3600
            $0.totalSeconds = 3600
            $0.remainingSeconds = 3480
            $0.endDate = Fixture.startedAt.addingTimeInterval(3480)
        }
        await store.receive(\.effect.changeTargetResponse) {
            $0.isChangingTarget = false
            $0.session.targetDurationSeconds = 1500
            $0.totalSeconds = 1500
            $0.remainingSeconds = 1380
            $0.endDate = Fixture.startedAt.addingTimeInterval(1380)
            $0.toast = message
        }

        #expect(events.value.isEmpty)
    }

    @Test func 응답보다_먼저_완주했으면_타이머를_되살리지_않는다() async {
        let gate = AsyncStream<Void>.makeStream()
        let store = makeStore(state(elapsed: 120, isRunning: true)) {
            for await _ in gate.stream { break }
            return .failure(.offline)
        }

        await store.send(.view(.targetDurationTapped(Fixture.fiveMinutes))) {
            $0.isChangingTarget = true
            $0.session.targetDurationSeconds = 300
            $0.totalSeconds = 300
            $0.remainingSeconds = 180
            $0.endDate = Fixture.startedAt.addingTimeInterval(180)
        }
        now.withValue { $0.addTimeInterval(180) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)
        gate.continuation.yield()
        await store.receive(\.effect.changeTargetResponse) {
            $0.isChangingTarget = false
            $0.toast = FocusSessionDetailFeature.Message.targetChangeFailedAfterFinish
        }
    }

    // MARK: - 완주

    @Test func 바꾼_뒤_완주하면_새_목표로_보고한다() async {
        let reported = LockIsolated<[(FocusSession, FocusSessionCompletion)]>([])
        let store = makeStore(state(elapsed: 120, isRunning: true), dependencies: {
            $0.completeFocusSessionUseCase.execute = { session, completion in
                reported.withValue { $0.append((session, completion)) }
                return .failure(.cancelled)
            }
        })

        await store.send(.view(.targetDurationTapped(Fixture.fiveMinutes))) {
            $0.isChangingTarget = true
            $0.session.targetDurationSeconds = 300
            $0.totalSeconds = 300
            $0.remainingSeconds = 180
            $0.endDate = Fixture.startedAt.addingTimeInterval(180)
        }
        await store.receive(\.effect.changeTargetResponse) {
            $0.isChangingTarget = false
        }
        now.withValue { $0.addTimeInterval(180) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)

        #expect(reported.value.first?.0.targetDurationSeconds == 300)
        #expect(reported.value.first?.1 == FocusSessionCompletion(actualDurationSeconds: 300, kind: .timerFinished))
    }

    // MARK: - 분석

    @Test(arguments: [true, false])
    func 서버가_받으면_바꾼_것을_한_번_남긴다(isRunning: Bool) async {
        let store = makeStore(state(elapsed: 120, isRunning: isRunning))
        store.exhaustivity = .off

        await store.send(.view(.targetDurationTapped(Fixture.hour)))
        await store.finish()

        let changes = events.value.filter { $0.name == "change_focus_time" }
        #expect(changes.count == 1)
        #expect(changes.first?.properties == [
            "from_seconds": 1500,
            "to_seconds": 3600,
            "elapsed_seconds": 120,
            "is_paused": .bool(!isRunning),
        ])
    }
}
