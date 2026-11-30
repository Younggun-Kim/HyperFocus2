import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import FocusTimer

private enum Fixture {
    static let startedAt = Date(timeIntervalSince1970: 1_770_339_600)
    static let session = FocusSession(id: "session-1", goal: "Reading", targetDurationSeconds: 1500, startedAt: startedAt)
    /// 방금 시작한 5분짜리 휴식
    static let rest = FocusRest(id: "rest-1", targetDurationSeconds: 300, canExtend: true)
}

@MainActor
struct FocusRestFeatureTests {
    private let clock = TestClock()
    /// Reducer가 읽는 지금 시각. `advance(seconds:)`가 시계와 함께 옮긴다.
    private let now = LockIsolated(Fixture.startedAt)

    private func makeStore(
        initialState: FocusRestFeature.State = .init(session: Fixture.session),
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FocusRestFeature> {
        TestStore(initialState: initialState) {
            FocusRestFeature()
        } withDependencies: { [clock, now] in
            $0.continuousClock = clock
            $0.date = DateGenerator { now.value }
            $0.startFocusRestUseCase.execute = { _ in .success(Fixture.rest) }
            dependencies(&$0)
        }
    }

    /// 서버에 남긴 휴식이 `elapsed`초째 돌고 있는 상태
    private func runningState(elapsed: Int = 0, rest: FocusRest? = Fixture.rest) -> FocusRestFeature.State {
        var state = pausedState(elapsed: elapsed, rest: rest)
        state.endDate = now.value.addingTimeInterval(TimeInterval(300 - elapsed))
        return state
    }

    private func pausedState(elapsed: Int, rest: FocusRest? = Fixture.rest) -> FocusRestFeature.State {
        var state = FocusRestFeature.State(session: Fixture.session)
        state.hasStarted = true
        state.rest = rest
        state.remainingSeconds = 300 - elapsed
        return state
    }

    private func advance(seconds: Int) async {
        now.withValue { $0.addTimeInterval(TimeInterval(seconds)) }
        await clock.advance(by: .seconds(seconds))
    }

    // MARK: - 시작

    @Test func 화면이_보이면_바로_쉬기_시작하고_서버에_휴식을_남긴다() async {
        let started = LockIsolated<[String]>([])
        let store = makeStore {
            $0.startFocusRestUseCase.execute = { id in
                started.withValue { $0.append(id) }
                return .success(Fixture.rest)
            }
        }

        await store.send(.view(.task)) {
            $0.hasStarted = true
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.receive(\.effect.startResponse.success) {
            $0.rest = Fixture.rest
        }
        await advance(seconds: 1)
        await store.receive(\.effect.timerTicked) {
            $0.remainingSeconds = 299
        }
        // 화면이 다시 보여도 또 시작하지 않는다.
        await store.send(.view(.task))

        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        #expect(started.value == ["session-1"])
    }

    @Test func 기기에서만_만든_세션의_휴식은_서버에_남기지_않고_쉰다() async {
        let session = FocusSession.local(
            FocusSessionStart(goal: "Reading", targetDurationSeconds: 1500),
            uuid: UUID(),
            startedAt: Fixture.startedAt
        )
        let store = makeStore(initialState: .init(session: session)) {
            $0.startFocusRestUseCase.execute = { _ in
                Issue.record("서버에 휴식을 남기지 않아야 한다")
                return .failure(.unknown)
            }
        }

        await store.send(.view(.task)) {
            $0.hasStarted = true
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
    }

    @Test func 서버에_남기지_못해도_알리고_계속_쉰다() async {
        let store = makeStore {
            $0.startFocusRestUseCase.execute = { _ in .failure(.offline) }
        }

        await store.send(.view(.task)) {
            $0.hasStarted = true
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.receive(\.effect.startResponse.failure) {
            $0.toast = "Please check your internet connection."
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
    }

    @Test func 진행_중이던_휴식을_이어받으면_서버가_아는_시간에_맞춘다() async {
        let continued = FocusRest(id: "rest-0", targetDurationSeconds: 600, actualDurationSeconds: 400, canExtend: false)
        var state = FocusRestFeature.State(session: Fixture.session)
        state.hasStarted = true
        state.endDate = now.value.addingTimeInterval(300)
        let store = makeStore(initialState: state)

        await store.send(.effect(.startResponse(.success(continued)))) {
            $0.rest = continued
            $0.totalSeconds = 600
            $0.remainingSeconds = 200
            $0.endDate = Fixture.startedAt.addingTimeInterval(200)
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
    }

    // MARK: - 타이머

    @Test func 멈췄다_다시_시작하면_남은_시간부터_센다() async {
        let store = makeStore(initialState: runningState())

        now.withValue { $0.addTimeInterval(10) }
        await store.send(.view(.pauseTapped)) {
            $0.remainingSeconds = 290
            $0.endDate = nil
        }
        await store.send(.view(.playTapped)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
    }

    @Test func 시간이_다_되면_어떻게_끝낼지_묻는다() async {
        let store = makeStore(initialState: runningState())

        now.withValue { $0.addTimeInterval(300) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.alert = .restCompleted(goal: "Reading")
        }
    }

    @Test func 뒤에_있는_동안_시간이_다_됐으면_돌아와서_묻는다() async {
        let store = makeStore(initialState: runningState())

        now.withValue { $0.addTimeInterval(900) }
        await store.send(.view(.sceneActivated)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.alert = .restCompleted(goal: "Reading")
        }
    }

    @Test func 완료_버튼을_누르면_쉬는_중에도_어떻게_끝낼지_묻는다() async {
        let store = makeStore(initialState: pausedState(elapsed: 60))

        await store.send(.view(.checkTapped)) {
            $0.alert = .restCompleted(goal: "Reading")
        }
    }

    @Test(arguments: [
        ("Reading", "Continue focusing on\n\"Reading\"?"),
        ("", "Ready to focus again?"),
        (nil, "Ready to focus again?"),
    ])
    func 목표를_적었으면_그_목표로_묻고_아니면_목표_없이_묻는다(goal: String?, expected: String) throws {
        let alert = AlertState<FocusRestFeature.Alert>.restCompleted(goal: goal)

        #expect(String(state: try #require(alert.message)) == expected)
    }

    // MARK: - 끝내기

    @Test func 건너뛰면_서버에_알리고_건너뛴_것을_알린다() async {
        let skipped = LockIsolated<[String]>([])
        let store = makeStore(initialState: runningState(elapsed: 30)) {
            $0.skipFocusRestUseCase.execute = { id in
                skipped.withValue { $0.append(id) }
                return .success(())
            }
        }

        await store.send(.view(.skipTapped)) {
            $0.isBusy = true
            $0.endDate = nil
        }
        await store.receive(\.effect.endReported)
        await store.receive(\.delegate, .skipped)

        #expect(skipped.value == ["rest-1"])
    }

    @Test func 같은_목표로_이어_가면_쉰_시간을_보내고_이어_가기를_알린다() async {
        let completed = LockIsolated<[Int]>([])
        var state = pausedState(elapsed: 300)
        state.alert = .restCompleted(goal: "Reading")
        let store = makeStore(initialState: state) {
            $0.completeFocusRestUseCase.execute = { _, seconds in
                completed.withValue { $0.append(seconds) }
                return .success(())
            }
        }

        await store.send(.alert(.presented(.resumeFlowTapped))) {
            $0.alert = nil
            $0.isBusy = true
        }
        await store.receive(\.effect.endReported)
        await store.receive(\.delegate, .resumeFlow)

        #expect(completed.value == [300])
    }

    @Test func 서버에_알리지_못해도_화면은_끝낸다() async {
        var state = pausedState(elapsed: 300)
        state.alert = .restCompleted(goal: "Reading")
        let store = makeStore(initialState: state) {
            $0.completeFocusRestUseCase.execute = { _, _ in .failure(.offline) }
        }

        await store.send(.alert(.presented(.nextTaskTapped))) {
            $0.alert = nil
            $0.isBusy = true
        }
        await store.receive(\.effect.endReported)
        await store.receive(\.delegate, .nextTask)
    }

    @Test func 서버에_남기지_못한_휴식은_알리지_않고_끝낸다() async {
        // skipFocusRestUseCase를 넣지 않았다. 불리면 테스트가 실패한다.
        let store = makeStore(initialState: runningState(elapsed: 30, rest: nil))

        await store.send(.view(.skipTapped)) {
            $0.isBusy = true
            $0.endDate = nil
        }
        await store.receive(\.effect.endReported)
        await store.receive(\.delegate, .skipped)
    }

    // MARK: - 연장

    @Test func 연장하면_늘어난_만큼_더_쉰다() async {
        var state = pausedState(elapsed: 300)
        state.alert = .restCompleted(goal: "Reading")
        let store = makeStore(initialState: state) {
            $0.extendFocusRestUseCase.execute = { _ in
                .success(FocusRestExtension(targetDurationSeconds: 600, canExtend: false))
            }
        }

        await store.send(.alert(.presented(.extendTapped))) {
            $0.alert = nil
            $0.isBusy = true
        }
        await store.receive(\.effect.extendResponse.success) {
            $0.isBusy = false
            $0.totalSeconds = 600
            $0.remainingSeconds = 300
            $0.rest = FocusRest(id: "rest-1", targetDurationSeconds: 600, canExtend: false)
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
    }

    @Test func 더_연장할_수_없으면_보내지_않고_알린다() async {
        // extendFocusRestUseCase를 넣지 않았다. 불리면 테스트가 실패한다.
        var state = pausedState(elapsed: 300, rest: FocusRest(id: "rest-1", targetDurationSeconds: 300, canExtend: false))
        state.alert = .restCompleted(goal: "Reading")
        let store = makeStore(initialState: state)

        await store.send(.alert(.presented(.extendTapped))) {
            $0.alert = nil
            $0.toast = "Rest can't be extended."
        }
    }

    @Test func 연장에_실패하면_화면에_남아_알리고_다시_고를_수_있다() async {
        var state = pausedState(elapsed: 300)
        state.alert = .restCompleted(goal: "Reading")
        let store = makeStore(initialState: state) {
            $0.extendFocusRestUseCase.execute = { _ in .failure(.unknown) }
        }

        await store.send(.alert(.presented(.extendTapped))) {
            $0.alert = nil
            $0.isBusy = true
        }
        await store.receive(\.effect.extendResponse.failure) {
            $0.isBusy = false
            $0.toast = "Please try again in a moment."
        }
        await store.send(.view(.checkTapped)) {
            $0.alert = .restCompleted(goal: "Reading")
        }
    }
}
