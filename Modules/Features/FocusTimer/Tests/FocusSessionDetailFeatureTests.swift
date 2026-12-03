import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import FocusTimer

private enum Fixture {
    static let startedAt = Date(timeIntervalSince1970: 1_770_339_600)
    /// 5분짜리 세션
    static let session = FocusSession(
        id: "session-1",
        goal: "Reading",
        targetDurationSeconds: 300,
        startedAt: startedAt
    )
}

/// `Result<Void, _>`의 `.success`/`.failure`까지 내려가는 key path는 Swift 6.4.2 컴파일러가 IRGen에서 크래시한다.
/// 그래서 `\.effect.abandonResponse`까지만 맞추고 결과는 상태 변화와 delegate로 검증한다.
@MainActor
struct FocusSessionDetailFeatureTests {
    private let clock = TestClock()
    /// Reducer가 읽는 지금 시각. `advance(seconds:)`가 시계와 함께 옮긴다.
    private let now = LockIsolated(Fixture.startedAt)

    private func makeStore(
        initialState: FocusSessionDetailFeature.State = .init(session: Fixture.session),
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FocusSessionDetailFeature> {
        TestStore(initialState: initialState) {
            FocusSessionDetailFeature()
        } withDependencies: { [clock, now] in
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.stubFocusSessionDetail()
            dependencies(&$0)
        }
    }

    /// 타이머가 돌고 있는 상태. `elapsed`초만큼 이미 집중했다.
    private func runningState(elapsed: Int = 0) -> FocusSessionDetailFeature.State {
        var state = FocusSessionDetailFeature.State(session: Fixture.session)
        state.remainingSeconds = 300 - elapsed
        state.endDate = now.value.addingTimeInterval(TimeInterval(300 - elapsed))
        return state
    }

    /// 타이머가 멈춘 상태. `elapsed`초만큼 이미 집중했다.
    private func pausedState(elapsed: Int) -> FocusSessionDetailFeature.State {
        var state = FocusSessionDetailFeature.State(session: Fixture.session)
        state.remainingSeconds = 300 - elapsed
        return state
    }

    private func advance(seconds: Int) async {
        now.withValue { $0.addTimeInterval(TimeInterval(seconds)) }
        await clock.advance(by: .seconds(seconds))
    }

    // MARK: - 타이머

    @Test func 화면이_보이면_타이머를_시작하고_도착을_남긴다() async {
        let recorded = LockIsolated<[Int]>([])
        let store = makeStore {
            $0.recordFocusProgressUseCase.execute = { _, seconds in
                recorded.withValue { $0.append(seconds) }
                return .success(())
            }
        }

        await store.send(.view(.task)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.receive(\.effect.soundsResponse)
        await advance(seconds: 1)
        await store.receive(\.effect.timerTicked) {
            $0.remainingSeconds = 299
        }
        #expect(recorded.value == [0])

        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        await store.finish()
    }

    @Test func 이미_집중한_시간이_있는_세션은_남은_시간부터_센다() {
        var session = Fixture.session
        session.actualDurationSeconds = 120

        let state = FocusSessionDetailFeature.State(session: session)

        #expect(state.remainingSeconds == 180)
        #expect(state.elapsedSeconds == 120)
        #expect(state.progress == 0.6)
    }

    @Test func 멈추면_타이머가_서고_서버에_알린다() async {
        let paused = LockIsolated<String?>(nil)
        let store = makeStore(initialState: runningState()) {
            $0.pauseFocusSessionUseCase.execute = { id in
                paused.setValue(id)
                return .success(())
            }
        }

        // 틱 사이에 멈춰도 그때까지 지난 시간이 반영된다.
        now.withValue { $0.addTimeInterval(10) }
        await store.send(.view(.pauseTapped)) {
            $0.remainingSeconds = 290
            $0.endDate = nil
        }
        await store.finish()
        #expect(paused.value == "session-1")
    }

    @Test func 이어받은_세션은_남은_시간부터_돌고_서버에_다시_시작을_알린다() async {
        let resumed = LockIsolated<[FocusSession.ID]>([])
        var session = Fixture.session
        session.actualDurationSeconds = 100
        let store = makeStore(initialState: FocusSessionDetailFeature.State(session: session, isRestored: true)) {
            $0.resumeFocusSessionUseCase.execute = { id in
                resumed.withValue { $0.append(id) }
                return .success(nil)
            }
        }

        await store.send(.view(.task)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(200)
        }
        await store.receive(\.effect.soundsResponse)
        #expect(resumed.value == [session.id])

        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        await store.finish()
    }

    @Test func 이어받은_세션에_남은_시간이_없으면_알리지_않고_완료_시트를_띄운다() async {
        var session = Fixture.session
        session.actualDurationSeconds = 300
        let store = makeStore(initialState: FocusSessionDetailFeature.State(session: session, isRestored: true))

        await store.send(.view(.task)) {
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.soundsResponse)
        await store.receive(\.effect.timerFinishReportResponse)
        await store.finish()
    }

    @Test func 서버에_알리지_못해도_타이머는_다시_돈다() async {
        let store = makeStore(initialState: pausedState(elapsed: 10)) {
            $0.resumeFocusSessionUseCase.execute = { _ in .failure(.offline) }
        }

        await store.send(.view(.playTapped)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(290)
        }
        await advance(seconds: 1)
        await store.receive(\.effect.timerTicked) {
            $0.remainingSeconds = 289
        }

        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        await store.finish()
    }

    @Test func 시간이_다_되면_타이머를_끝내고_완료_시트를_띄운다() async {
        let store = makeStore(initialState: pausedState(elapsed: 299))

        await store.send(.view(.task)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(1)
        }
        await store.receive(\.effect.soundsResponse)
        await advance(seconds: 1)
        await store.receive(\.effect.timerTicked) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)
    }

    @Test func 뒤에_있다_돌아오면_지난_시간만큼_줄어든다() async {
        let store = makeStore(initialState: runningState())

        now.withValue { $0.addTimeInterval(120) }
        await store.send(.view(.sceneActivated)) {
            $0.remainingSeconds = 180
        }
    }

    @Test func 뒤에_있는_동안_시간이_다_됐으면_돌아와서_완료_시트를_띄운다() async {
        let store = makeStore(initialState: runningState())

        now.withValue { $0.addTimeInterval(600) }
        await store.send(.view(.sceneActivated)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)
    }

    @Test func 타이머가_도는_중에_뒤로_가면_집중한_시간을_남긴다() async {
        let recorded = LockIsolated<[Int]>([])
        let store = makeStore(initialState: runningState()) {
            $0.recordFocusProgressUseCase.execute = { _, seconds in
                recorded.withValue { $0.append(seconds) }
                return .success(())
            }
        }

        now.withValue { $0.addTimeInterval(45) }
        await store.send(.view(.sceneBackgrounded)) {
            $0.remainingSeconds = 255
        }
        await store.finish()
        #expect(recorded.value == [45])
    }

    @Test func 멈춘_채로_뒤로_가면_남기지_않는다() async {
        // recordFocusProgressUseCase가 불리면 기록이 남아 아래 기대가 깨진다.
        let recorded = LockIsolated(false)
        let store = makeStore(initialState: pausedState(elapsed: 45)) {
            $0.recordFocusProgressUseCase.execute = { _, _ in
                recorded.setValue(true)
                return .success(())
            }
        }

        await store.send(.view(.sceneBackgrounded))
        await store.finish()
        #expect(!recorded.value)
    }

    // MARK: - 끝낼지 묻기

    @Test func 얼마_집중하지_않고_끝내려_하면_멈추고_이어_가기를_먼저_권한다() async {
        let store = makeStore(initialState: runningState(elapsed: 180))

        await store.send(.view(.checkTapped)) {
            $0.endDate = nil
            $0.alert = .earlyWrapUp
        }
    }

    @Test func 충분히_집중하고_끝내려_하면_멈추고_저장을_먼저_권한다() async {
        let store = makeStore(initialState: runningState(elapsed: 181))

        await store.send(.view(.checkTapped)) {
            $0.endDate = nil
            $0.alert = .wrapUp
        }
    }

    @Test func 이어_가기를_고르면_타이머가_다시_돈다() async {
        var state = pausedState(elapsed: 60)
        state.alert = .earlyWrapUp
        let store = makeStore(initialState: state)

        await store.send(.alert(.presented(.resumeTapped))) {
            $0.alert = nil
            $0.endDate = Fixture.startedAt.addingTimeInterval(240)
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        await store.finish()
    }

    @Test func 저장을_고르면_완료_시트를_띄운다() async {
        var state = pausedState(elapsed: 200)
        state.alert = .wrapUp
        let store = makeStore(initialState: state)

        await store.send(.alert(.presented(.saveTapped))) {
            $0.alert = nil
            $0.sheet = .completed
        }
    }

    @Test func 지우기를_고르면_이유를_묻는다() async {
        var state = pausedState(elapsed: 200)
        state.alert = .wrapUp
        let store = makeStore(initialState: state)

        await store.send(.alert(.presented(.discardTapped))) {
            $0.alert = nil
            $0.sheet = .abandonReason
        }
    }

    @Test func 시간이_다_된_뒤에는_묻지_않고_완료_시트를_다시_띄운다() async {
        let store = makeStore(initialState: pausedState(elapsed: 300))

        await store.send(.view(.checkTapped)) {
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)
        await store.send(.view(.sheetDismissed)) {
            $0.sheet = nil
        }
        // 완주는 한 번만 보고한다.
        await store.send(.view(.playTapped)) {
            $0.sheet = .completed
        }
    }

    // MARK: - 시간이 다 되면 완주 보고

    @Test func 시간이_다_되면_완료_시트를_누르지_않아도_완주를_보고한다() async {
        let received = LockIsolated<[(String, FocusSessionCompletion)]>([])
        let store = makeStore(initialState: runningState()) {
            $0.completeFocusSessionUseCase.execute = { session, completion in
                received.withValue { $0.append((session.id, completion)) }
                return .success(.recorded(accepted: true))
            }
        }

        now.withValue { $0.addTimeInterval(300) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse) {
            $0.recordedAccepted = true
        }

        #expect(received.value.count == 1)
        #expect(received.value.first?.0 == "session-1")
        #expect(received.value.first?.1 == FocusSessionCompletion(actualDurationSeconds: 300, kind: .timerFinished))
    }

    @Test func 집중한_시간이_없으면_완주를_보고하지_않는다() async {
        var session = Fixture.session
        session.targetDurationSeconds = nil
        let reported = LockIsolated(false)
        let store = makeStore(initialState: FocusSessionDetailFeature.State(session: session)) {
            $0.completeFocusSessionUseCase.execute = { _, _ in
                reported.setValue(true)
                return .success(.recorded(accepted: true))
            }
        }

        await store.send(.view(.task)) {
            $0.sheet = .completed
        }
        await store.receive(\.effect.soundsResponse)
        await store.finish()

        #expect(!reported.value)
    }

    @Test func 보고가_기록에_남았으면_만족도_없이_끝낼_때_다시_보내지_않는다() async {
        var state = pausedState(elapsed: 300)
        state.sheet = .completed
        state.hasReportedTimerFinish = true
        state.recordedAccepted = true
        let sent = LockIsolated(false)
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, _ in
                sent.setValue(true)
                return .success(.recorded(accepted: true))
            }
        }

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        await store.receive(\.delegate.completed, .recorded(accepted: true))

        #expect(!sent.value)
    }

    @Test func 보고가_기록에_남은_뒤_만족도를_골랐으면_다시_보내고_닿지_못해도_기록된_것으로_끝낸다() async {
        var state = pausedState(elapsed: 300)
        state.sheet = .completed
        state.hasReportedTimerFinish = true
        state.recordedAccepted = true
        state.satisfaction = .good
        let received = LockIsolated<FocusSessionCompletion?>(nil)
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, completion in
                received.setValue(completion)
                return .success(.savedOnDevice)
            }
        }

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        await store.receive(\.delegate.completed, .recorded(accepted: true))

        let expected = FocusSessionCompletion(actualDurationSeconds: 300, kind: .timerFinished, satisfaction: .good)
        #expect(received.value == expected)
    }

    @Test func 보고가_기기에만_남았으면_끝낼_때_다시_보낸다() async {
        let outcomes = LockIsolated<[FocusCompletionOutcome]>([.savedOnDevice, .recorded(accepted: true)])
        let store = makeStore(initialState: runningState()) {
            $0.completeFocusSessionUseCase.execute = { _, _ in
                .success(outcomes.withValue { $0.removeFirst() })
            }
        }

        now.withValue { $0.addTimeInterval(300) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        await store.receive(\.delegate.completed, .recorded(accepted: true))
        #expect(outcomes.value.isEmpty)
    }

    // MARK: - 기록에 남기기

    @Test func 만족도는_다시_누르면_고르지_않은_것으로_돌아간다() async {
        let store = makeStore(initialState: pausedState(elapsed: 200))

        await store.send(.view(.satisfactionTapped(.good))) {
            $0.satisfaction = .good
        }
        await store.send(.view(.satisfactionTapped(.hyperfocus))) {
            $0.satisfaction = .hyperfocus
        }
        await store.send(.view(.satisfactionTapped(.hyperfocus))) {
            $0.satisfaction = nil
        }
    }

    @Test func 일찍_끝내면_집중한_시간과_만족도를_보내고_완료를_알린다() async {
        let received = LockIsolated<(String, FocusSessionCompletion)?>(nil)
        var state = pausedState(elapsed: 200)
        state.sheet = .completed
        state.satisfaction = .good
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { session, completion in
                received.setValue((session.id, completion))
                return .success(.recorded(accepted: true))
            }
        }

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        await store.receive(\.delegate.completed, .recorded(accepted: true))

        #expect(received.value?.0 == "session-1")
        let expected = FocusSessionCompletion(actualDurationSeconds: 200, kind: .savedEarly, satisfaction: .good)
        #expect(received.value?.1 == expected)
    }

    @Test func 시간을_다_채우고_끝내면_타이머가_끝낸_것으로_보낸다() async {
        let received = LockIsolated<FocusSessionCompletion?>(nil)
        var state = pausedState(elapsed: 300)
        state.sheet = .completed
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, completion in
                received.setValue(completion)
                return .success(.savedOnDevice)
            }
        }

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        // 서버에 닿지 못해 기기에만 남았어도 화면은 끝낸다.
        await store.receive(\.delegate.completed, .savedOnDevice)

        #expect(received.value == FocusSessionCompletion(actualDurationSeconds: 300, kind: .timerFinished))
    }

    @Test func 서버가_거절하면_화면에_남아_알리고_다시_시도할_수_있다() async {
        var state = pausedState(elapsed: 200)
        state.sheet = .completed
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, _ in .failure(.invalid(statusCode: nil)) }
        }

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse) {
            $0.isEnding = false
            $0.toast = "Please try again in a moment."
        }
        await store.send(.view(.toastDismissed)) {
            $0.toast = nil
        }
        await store.send(.view(.checkTapped)) {
            $0.alert = .wrapUp
        }
    }

    @Test func 끝내는_응답을_기다리는_동안에는_버튼을_받지_않는다() async {
        var state = pausedState(elapsed: 200)
        state.isEnding = true
        let store = makeStore(initialState: state)

        await store.send(.view(.playTapped))
        await store.send(.view(.checkTapped))
        await store.send(.view(.finishTapped))
        await store.send(.view(.abandonReasonTapped(.discarded)))
    }

    // MARK: - 그만두기

    @Test func 이유를_고르면_집중한_시간과_함께_보내고_그만둔_것을_알린다() async {
        let received = LockIsolated<(FocusSession, FocusAbandonReason)?>(nil)
        var state = pausedState(elapsed: 95)
        state.sheet = .abandonReason
        let store = makeStore(initialState: state) {
            $0.abandonFocusSessionUseCase.execute = { session, reason in
                received.setValue((session, reason))
                return .success(())
            }
        }

        await store.send(.view(.abandonReasonTapped(.interrupted))) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.abandonResponse)
        await store.receive(\.delegate.abandoned, .interrupted)

        var expected = Fixture.session
        expected.actualDurationSeconds = 95
        #expect(received.value?.0 == expected)
        #expect(received.value?.1 == .interrupted)
    }

    @Test func 그만두지_못하면_화면에_남아_알린다() async {
        var state = pausedState(elapsed: 95)
        state.sheet = .abandonReason
        let store = makeStore(initialState: state) {
            $0.abandonFocusSessionUseCase.execute = { _, _ in .failure(.unknown) }
        }

        await store.send(.view(.abandonReasonTapped(.discarded))) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.abandonResponse) {
            $0.isEnding = false
            $0.toast = "Please try again in a moment."
        }
    }
}
