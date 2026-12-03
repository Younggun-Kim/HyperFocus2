import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import FocusTimer

/// 테스트 전체가 함께 쓰는 값. `@MainActor` 밖에 두어 UseCase 클로저에서도 읽는다.
private enum Fixture {
    static let reading = FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500)
    static let suggestions = FocusSuggestions(goals: [reading], durations: FocusDuration.defaults)
    static let session = FocusSession(
        id: "session-1",
        goal: "Reading",
        targetDurationSeconds: 1500,
        startedAt: Date(timeIntervalSince1970: 1_770_339_600)
    )
    static let claimable = FocusSession(
        id: "claimable-1",
        actualDurationSeconds: 2764,
        startedAt: Date(timeIntervalSince1970: 1_770_253_200)
    )
}

/// `Result<Void, _>`의 `.success`/`.failure`까지 내려가는 key path는 Swift 6.4.2 컴파일러가 IRGen에서 크래시한다.
/// 그래서 `\.effect.claimResponse`까지만 맞추고 결과는 상태 변화로 검증한다.
@MainActor
struct FocusHomeFeatureTests {
    private func makeStore(
        initialState: FocusHomeFeature.State = .init(),
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FocusHomeFeature> {
        TestStore(initialState: initialState) {
            FocusHomeFeature()
        } withDependencies: {
            $0.fetchFocusSuggestionsUseCase.execute = { .success(Fixture.suggestions) }
            $0.fetchClaimableSessionsUseCase.execute = { .success([]) }
            $0.observeSettingUseCase.execute = { AsyncStream { $0.finish() } }
            dependencies(&$0)
        }
    }

    /// 추천을 받아 첫 시간이 골라진 상태
    private var loadedState: FocusHomeFeature.State {
        var state = FocusHomeFeature.State()
        state.suggestions = Fixture.suggestions
        state.selectedDuration = FocusDuration.defaults[0]
        return state
    }

    // MARK: - 불러오기

    /// 추천과 되찾을 세션은 동시에 받아서 응답 순서가 정해져 있지 않다. 순서 대신 끝난 상태를 본다.
    private func loadHome(_ store: TestStoreOf<FocusHomeFeature>) async {
        store.exhaustivity = .off
        await store.send(.view(.task))
        await store.finish()
        // 받은 액션을 확인한 것으로 넘겨야 `store.state`에 반영된다.
        await store.skipReceivedActions()
    }

    @Test func 화면이_보이면_추천을_받고_첫_시간을_고른다() async {
        let store = makeStore()

        await loadHome(store)

        #expect(store.state.suggestions == Fixture.suggestions)
        #expect(store.state.selectedDuration == FocusDuration.defaults[0])
        #expect(store.state.claimable == nil)
    }

    @Test func 다시_받아도_고른_시간이_목록에_있으면_그대로_둔다() async {
        var state = loadedState
        state.selectedDuration = FocusDuration.defaults[2]
        let store = makeStore(initialState: state)

        await loadHome(store)

        #expect(store.state.selectedDuration == FocusDuration.defaults[2])
    }

    @Test func 되찾을_세션이_있으면_닫지_않은_첫_세션을_묻는다() async {
        let dismissed = FocusSession(id: "dismissed", startedAt: Fixture.claimable.startedAt)
        var state = loadedState
        state.handledClaimIDs = ["dismissed"]
        let store = makeStore(initialState: state) {
            $0.fetchClaimableSessionsUseCase.execute = { .success([dismissed, Fixture.claimable]) }
        }

        await loadHome(store)

        #expect(store.state.claimable == Fixture.claimable)
    }

    @Test func 이미_처리한_세션뿐이면_묻지_않는다() async {
        var state = loadedState
        state.handledClaimIDs = ["claimable-1"]
        let store = makeStore(initialState: state) {
            $0.fetchClaimableSessionsUseCase.execute = { .success([Fixture.claimable]) }
        }

        await loadHome(store)

        #expect(store.state.claimable == nil)
    }

    @Test func 되찾을지_물을_세션이_없으면_다른_것을_물어도_된다고_알린다() async {
        var state = loadedState
        state.handledClaimIDs = ["claimable-1"]
        let store = makeStore(initialState: state)

        await store.send(.effect(.claimableResponse(.success([Fixture.claimable]))))
        await store.receive(\.delegate.readyForPrompt)
    }

    @Test func 되찾을지_묻는_동안에는_다른_것을_물어도_된다고_알리지_않는다() async {
        let store = makeStore(initialState: loadedState)

        await store.send(.effect(.claimableResponse(.success([Fixture.claimable])))) {
            $0.claimable = Fixture.claimable
        }
    }

    @Test func 되찾을_세션을_받지_못하면_알리지_않는다() async {
        let store = makeStore(initialState: loadedState) {
            $0.fetchClaimableSessionsUseCase.execute = { .failure(.offline) }
        }

        await loadHome(store)

        #expect(store.state.claimable == nil)
        #expect(store.state.toast == nil)
    }

    @Test func 되찾을_세션을_받지_못해도_다른_것을_물어도_된다고_알린다() async {
        let store = makeStore(initialState: loadedState)

        await store.send(.effect(.claimableResponse(.failure(.offline))))
        await store.receive(\.delegate.readyForPrompt)
    }

    // MARK: - 목표와 시간

    @Test func 목표_추천을_고르면_목표와_그때_쓴_시간을_고른다() async {
        let store = makeStore(initialState: loadedState)

        await store.send(.view(.goalSuggestionTapped(Fixture.reading))) {
            $0.selectedGoal = Fixture.reading
            $0.goal = "Reading"
            $0.selectedDuration = FocusDuration.defaults[2]
            $0.hasTrackedGoalInput = true
        }
    }

    @Test func 추천의_시간이_목록에_없으면_첫_시간을_고른다() async {
        var state = loadedState
        state.selectedDuration = FocusDuration.defaults[3]
        let store = makeStore(initialState: state)
        let unknownDuration = FocusGoalSuggestion(goal: "Running", durationSeconds: 1234)

        await store.send(.view(.goalSuggestionTapped(unknownDuration))) {
            $0.selectedGoal = unknownDuration
            $0.goal = "Running"
            $0.selectedDuration = FocusDuration.defaults[0]
            $0.hasTrackedGoalInput = true
        }
    }

    @Test func 목표를_고친_뒤에는_추천을_고른_상태가_풀린다() async {
        var state = loadedState
        state.selectedGoal = Fixture.reading
        state.goal = "Reading"
        let store = makeStore(initialState: state)

        await store.send(.view(.goalChanged("Reading a book"))) {
            $0.goal = "Reading a book"
            $0.selectedGoal = nil
            $0.hasTrackedGoalInput = true
        }
    }

    @Test func 목표가_너무_길면_받지_않고_알린다() async {
        var state = loadedState
        state.goal = "Reading"
        let store = makeStore(initialState: state)
        let tooLong = String(repeating: "a", count: FocusSessionStart.maxGoalLength + 1)

        await store.send(.view(.goalChanged(tooLong))) {
            $0.toast = "Goal can be up to 60 characters."
        }
        await store.send(.view(.toastDismissed)) {
            $0.toast = nil
        }
    }

    @Test func 추천으로_고른_목표가_너무_길면_시작하지_않고_알린다() async {
        let started = LockIsolated(false)
        var state = loadedState
        state.goal = String(repeating: "a", count: FocusSessionStart.maxGoalLength + 1)
        let store = makeStore(initialState: state) {
            $0.startFocusSessionUseCase.execute = { _ in
                started.setValue(true)
                return .failure(.unknown)
            }
        }

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
            $0.toast = "Goal can be up to 60 characters."
        }
        await store.finish()
        #expect(started.value == false)
    }

    @Test func 목표는_최대_길이까지_받는다() async {
        let store = makeStore(initialState: loadedState)
        let maxLength = String(repeating: "a", count: FocusSessionStart.maxGoalLength)

        await store.send(.view(.goalChanged(maxLength))) {
            $0.goal = maxLength
            $0.hasTrackedGoalInput = true
        }
    }

    @Test func 시간을_고른다() async {
        let store = makeStore(initialState: loadedState)

        await store.send(.view(.durationTapped(FocusDuration.defaults[1]))) {
            $0.selectedDuration = FocusDuration.defaults[1]
            $0.isDurationCustomized = true
        }
    }

    // MARK: - 시작

    @Test func 시작하면_목표와_시간을_보내고_sessionStarted_delegate를_보낸다() async {
        let received = LockIsolated<FocusSessionStart?>(nil)
        var state = loadedState
        state.goal = "  Reading  "
        let store = makeStore(initialState: state) {
            $0.startFocusSessionUseCase.execute = { request in
                received.setValue(request)
                return .success(StartedFocusSession(session: Fixture.session))
            }
        }

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
            $0.isStarting = true
        }
        await store.receive(\.effect.startResponse.success) {
            $0.isStarting = false
            $0.startedSession = Fixture.session
        }
        await store.receive(\.delegate.sessionStarted, Fixture.session)
        #expect(received.value == FocusSessionStart(goal: "Reading", targetDurationSeconds: 300))
    }

    @Test func 세션을_기록에_남기고_끝내면_다시_시작할_수_있고_목표를_비운다() async {
        var state = loadedState
        state.startedSession = Fixture.session
        state.goal = "Reading"
        state.selectedGoal = Fixture.reading
        let store = makeStore(initialState: state)

        await store.send(.sessionEnded(.completed(.recorded(accepted: true)))) {
            $0.startedSession = nil
            $0.goal = ""
            $0.selectedGoal = nil
        }
    }

    @Test func 세션이_기기에만_남았으면_나중에_보낸다고_알린다() async {
        var state = loadedState
        state.startedSession = Fixture.session
        let store = makeStore(initialState: state)

        await store.send(.sessionEnded(.completed(.savedOnDevice))) {
            $0.startedSession = nil
            $0.toast = "Saved on this device. We'll sync it when you're back online."
        }
    }

    @Test(arguments: [
        (FocusAbandonReason.mindWandered, "My mind wandered 🦋"),
        (.interrupted, "I got interrupted 🔔"),
        (.discarded, "Just discard it 🗑️"),
    ])
    func 세션을_그만두면_고른_이유를_알리고_다시_시작할_수_있게_목표는_남긴다(
        reason: FocusAbandonReason,
        toast: String
    ) async {
        var state = loadedState
        state.startedSession = Fixture.session
        state.goal = "Reading"
        let store = makeStore(initialState: state)

        await store.send(.sessionEnded(.abandoned(reason))) {
            $0.startedSession = nil
            $0.toast = toast
        }
    }

    @Test func 세션을_끝내고_쉬기로_하면_다시_시작할_수_있고_목표는_남긴다() async {
        var state = loadedState
        state.startedSession = Fixture.session
        state.goal = "Reading"
        let store = makeStore(initialState: state)

        await store.send(.sessionEnded(.restRequested(Fixture.session, .recorded(accepted: true)))) {
            $0.startedSession = nil
        }
    }

    @Test func 휴식을_끝내고_이어_가면_적어_둔_목표와_시간으로_다시_시작한다() async {
        let received = LockIsolated<FocusSessionStart?>(nil)
        var state = loadedState
        state.goal = "Reading"
        let store = makeStore(initialState: state) {
            $0.startFocusSessionUseCase.execute = { request in
                received.setValue(request)
                return .success(StartedFocusSession(session: Fixture.session))
            }
        }

        await store.send(.restEnded(.resumeFlow)) {
            $0.isStarting = true
        }
        await store.receive(\.effect.startResponse.success) {
            $0.isStarting = false
            $0.startedSession = Fixture.session
        }
        await store.receive(\.delegate.sessionStarted, Fixture.session)

        #expect(received.value == FocusSessionStart(goal: "Reading", targetDurationSeconds: 300))
    }

    @Test(arguments: [FocusRestFeature.Action.Delegate.nextTask, .skipped])
    func 휴식을_끝내고_이어_가지_않으면_목표를_비운다(end: FocusRestFeature.Action.Delegate) async {
        var state = loadedState
        state.goal = "Reading"
        state.selectedGoal = Fixture.reading
        let store = makeStore(initialState: state)

        await store.send(.restEnded(end)) {
            $0.goal = ""
            $0.selectedGoal = nil
        }
    }

    @Test func 시작_응답을_기다리는_동안_다시_눌러도_보내지_않는다() async {
        var state = loadedState
        state.isStarting = true
        let store = makeStore(initialState: state)

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
        }
    }

    @Test func 이미_시작한_세션이_있으면_다시_시작하지_않고_알린다() async {
        var state = loadedState
        state.startedSession = Fixture.session
        let store = makeStore(initialState: state)

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
            $0.toast = "Your focus session has already started."
        }
    }

    @Test func 시간을_고르지_않았으면_시작하지_않고_알린다() async {
        let store = makeStore()

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
            $0.toast = "Please select a focus time."
        }
    }

    @Test func 시작에_실패하면_토스트로_알린다() async {
        let store = makeStore(initialState: loadedState) {
            $0.startFocusSessionUseCase.execute = { _ in .failure(.offline) }
        }

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
            $0.isStarting = true
        }
        await store.receive(\.effect.startResponse.failure) {
            $0.isStarting = false
            $0.toast = "Please check your internet connection."
        }
    }

    @Test func 시작이_취소되면_알리지_않는다() async {
        let store = makeStore(initialState: loadedState) {
            $0.startFocusSessionUseCase.execute = { _ in .failure(.cancelled) }
        }

        await store.send(.view(.startTapped)) {
            $0.startHapticAccessory = true
            $0.isStarting = true
        }
        await store.receive(\.effect.startResponse.failure) {
            $0.isStarting = false
        }
    }

    // MARK: - 햅틱

    @Test func 화면이_보이면_설정을_구독한다() async {
        let haptic = AppSetting(soundEnabled: true, hapticEnabled: false, alarmEnabled: true)
        let store = makeStore(initialState: loadedState) {
            $0.observeSettingUseCase.execute = {
                AsyncStream {
                    $0.yield(haptic)
                    $0.finish()
                }
            }
        }

        await loadHome(store)

        #expect(store.state.setting == haptic)
    }

    @Test func 햅틱을_껐으면_시작해도_진동하지_않는다() async {
        var state = loadedState
        state.setting.hapticEnabled = false
        let store = makeStore(initialState: state) {
            $0.startFocusSessionUseCase.execute = { _ in .success(StartedFocusSession(session: Fixture.session)) }
        }

        // `startHapticAccessory`가 바뀌지 않는다.
        await store.send(.view(.startTapped)) {
            $0.isStarting = true
        }
        await store.receive(\.effect.startResponse.success) {
            $0.isStarting = false
            $0.startedSession = Fixture.session
        }
        await store.receive(\.delegate.sessionStarted)
    }

    // MARK: - 되찾기

    @Test func 되찾으면_세션을_보내고_기록에_남았다고_알린다() async {
        let received = LockIsolated<FocusSession.ID?>(nil)
        var state = loadedState
        state.claimable = Fixture.claimable
        let store = makeStore(initialState: state) {
            $0.claimFocusSessionUseCase.execute = { id in
                received.setValue(id)
                return .success(Fixture.claimable)
            }
        }

        await store.send(.view(.claimSaveTapped)) {
            $0.claimable = nil
            $0.handledClaimIDs = ["claimable-1"]
        }
        await store.receive(\.effect.claimResponse) {
            $0.toast = "Saved to your log."
        }
        #expect(received.value == "claimable-1")
    }

    @Test func 되찾기에_실패하면_토스트로_알린다() async {
        var state = loadedState
        state.claimable = Fixture.claimable
        let store = makeStore(initialState: state) {
            $0.claimFocusSessionUseCase.execute = { _ in .failure(.unknown) }
        }

        await store.send(.view(.claimSaveTapped)) {
            $0.claimable = nil
            $0.handledClaimIDs = ["claimable-1"]
        }
        // 남기지 못했으니 다음에 다시 묻도록 기억을 지운다.
        await store.receive(\.effect.claimResponse) {
            $0.handledClaimIDs = []
            $0.toast = "Please try again in a moment."
        }
    }

    @Test func 되찾지_않기로_닫은_세션은_기억해_둔다() async {
        var state = loadedState
        state.claimable = Fixture.claimable
        let store = makeStore(initialState: state)

        await store.send(.view(.claimDismissed)) {
            $0.claimable = nil
            $0.handledClaimIDs = ["claimable-1"]
        }
    }
}
