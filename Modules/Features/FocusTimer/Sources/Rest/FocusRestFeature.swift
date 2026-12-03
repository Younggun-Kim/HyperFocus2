import Analytics
import BaseFeature
import ComposableArchitecture
import Domain
import Foundation

@Reducer
public struct FocusRestFeature {
    @ObservableState
    public struct State: Equatable {
        /// 방금 끝낸 집중 세션
        let session: FocusSession
        /// 서버에 남긴 휴식. 서버에 닿지 못했으면 nil이고, 그래도 타이머는 돈다.
        var rest: FocusRest?
        /// 쉬기로 한 시간(초). 연장하면 늘어난다.
        var totalSeconds = FocusRest.defaultDurationSeconds
        var remainingSeconds = FocusRest.defaultDurationSeconds
        /// 돌고 있는 타이머가 0이 되는 시각. 멈춰 있으면 nil이다.
        var endDate: Date?
        /// 화면이 처음 보였을 때 한 번만 시작한다.
        var hasStarted = false
        /// 끝내거나 연장하는 요청의 응답을 기다리는 중이다. 그동안 버튼을 받지 않는다.
        var isBusy = false
        /// 화면 아래에 잠깐 띄우는 안내. 뷰가 시간이 지나면 `toastDismissed`로 지운다.
        var toast: String?
        @Presents var alert: AlertState<Alert>?

        var isRunning: Bool { endDate != nil }

        var elapsedSeconds: Int { totalSeconds - remainingSeconds }

        /// 남은 시간의 비율(1 → 0)
        var progress: Double {
            totalSeconds > 0 ? Double(remainingSeconds) / Double(totalSeconds) : 0
        }

        public init(session: FocusSession) {
            self.session = session
        }
    }

    /// 휴식을 끝낼 때 묻는 알림의 버튼이 보내는 액션.
    public enum Alert: Equatable, Sendable {
        case resumeFlowTapped
        case nextTaskTapped
        case extendTapped
    }

    public enum Action {
        case view(ViewAction)
        case effect(EffectAction)
        case alert(PresentationAction<Alert>)
        case delegate(Delegate)

        /// 사용자와 시스템이 화면에 한 일.
        @CasePathable
        public enum ViewAction {
            /// 화면이 보이면 온다. 휴식을 바로 시작한다.
            case task
            case playTapped
            case pauseTapped
            case checkTapped
            case skipTapped
            case toastDismissed
            /// 앱이 다시 활성 상태가 됐다.
            case sceneActivated
        }

        /// 타이머와 UseCase 응답.
        @CasePathable
        public enum EffectAction {
            case timerTicked
            case startResponse(Result<FocusRest, DomainError>)
            case extendResponse(Result<FocusRestExtension, DomainError>)
            /// 서버에 끝을 알리는 요청이 끝났다. 알리지 못했어도 화면은 끝낸다.
            case endReported(Delegate)
        }

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            /// 쉬지 않고 건너뛰었다.
            case skipped
            /// 휴식을 끝내고 다른 일을 하려 한다.
            case nextTask
            /// 휴식을 끝내고 같은 목표로 바로 다시 집중하려 한다.
            case resumeFlow
        }
    }

    /// 사용자에게 보여 주는 안내 문구.
    enum Message {
        static let cannotExtend = "Rest can't be extended."
    }

    @Dependency(\.startFocusRestUseCase) var startFocusRestUseCase
    @Dependency(\.skipFocusRestUseCase) var skipFocusRestUseCase
    @Dependency(\.completeFocusRestUseCase) var completeFocusRestUseCase
    @Dependency(\.extendFocusRestUseCase) var extendFocusRestUseCase
    @Dependency(\.analyticsClient) var analyticsClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date.now) var now

    enum CancelID {
        case timer
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .view(let action):
                return viewAction(&state, action)

            case .effect(let action):
                return effectAction(&state, action)

            case .alert(.presented(.resumeFlowTapped)):
                return end(&state, .resumeFlow)

            case .alert(.presented(.nextTaskTapped)):
                return end(&state, .nextTask)

            case .alert(.presented(.extendTapped)):
                return extend(&state)

            case .alert, .delegate:
                return .none
            }
        }
        .ifLet(\.$alert, action: \.alert)
    }

    // MARK: - View

    private func viewAction(_ state: inout State, _ action: Action.ViewAction) -> Effect<Action> {
        switch action {
        case .task:
            guard !state.hasStarted else { return .none }
            state.hasStarted = true
            // 서버 응답을 기다리지 않고 쉬기 시작한다. 휴식은 서버 없이도 잴 수 있다.
            // 기기에서만 만든 세션은 서버에 없어 휴식도 서버에 남기지 않는다.
            guard !state.session.isLocal else { return startTimer(&state) }
            return .merge(
                startTimer(&state),
                .run { [id = state.session.id] send in
                    await send(.effect(.startResponse(startFocusRestUseCase.execute(id))))
                }
            )

        case .playTapped:
            return startTimer(&state)

        case .pauseTapped:
            _ = syncTimer(&state)
            state.endDate = nil
            return .cancel(id: CancelID.timer)

        case .checkTapped:
            guard !state.isBusy else { return .none }
            state.alert = .restCompleted(goal: state.session.goal)
            return .none

        case .skipTapped:
            return end(&state, .skipped)

        case .toastDismissed:
            state.toast = nil
            return .none

        case .sceneActivated:
            return syncTimer(&state)
        }
    }

    // MARK: - Effect

    private func effectAction(_ state: inout State, _ action: Action.EffectAction) -> Effect<Action> {
        switch action {
        case .timerTicked:
            return syncTimer(&state)

        case let .startResponse(.success(rest)):
            state.rest = rest
            // 서버에 남은 휴식만 시작으로 센다.
            let started = track(.startRestTimer(state.session))
            // 새로 시작한 휴식이면 기기가 재던 시간을 그대로 둔다.
            guard rest.actualDurationSeconds > 0 || rest.targetDurationSeconds != state.totalSeconds else {
                return started
            }
            // 진행 중이던 휴식을 이어받았다. 서버가 아는 시간에 맞춘다.
            let wasRunning = state.isRunning
            state.totalSeconds = rest.targetDurationSeconds
            state.remainingSeconds = max(0, rest.targetDurationSeconds - rest.actualDurationSeconds)
            state.endDate = nil
            return .merge(started, wasRunning ? startTimer(&state) : .none)

        case let .startResponse(.failure(error)):
            state.toast = error.failureMessage
            return .none

        case let .extendResponse(.success(extended)):
            state.isBusy = false
            _ = syncTimer(&state)
            state.alert = nil
            let added = max(0, extended.targetDurationSeconds - state.totalSeconds)
            state.totalSeconds += added
            state.remainingSeconds += added
            state.rest?.targetDurationSeconds = extended.targetDurationSeconds
            state.rest?.canExtend = extended.canExtend
            state.endDate = nil
            // 더 쉬기로 한 것도 휴식 한 번이 끝난 것으로 남긴다.
            return .merge(
                startTimer(&state),
                track(.endRestTimer(state.session, reason: "extended", elapsedSeconds: state.elapsedSeconds))
            )

        case let .extendResponse(.failure(error)):
            // 화면에 남긴다. 완료 버튼으로 어떻게 끝낼지 다시 고를 수 있다.
            state.isBusy = false
            state.toast = error.failureMessage
            return .none

        case let .endReported(end):
            return .send(.delegate(end))
        }
    }

    // MARK: - 타이머

    /// 남은 시간이 없으면 시작하지 않고 어떻게 끝낼지 묻는다.
    private func startTimer(_ state: inout State) -> Effect<Action> {
        guard !state.isBusy, !state.isRunning else { return .none }
        guard state.remainingSeconds > 0 else {
            state.alert = .restCompleted(goal: state.session.goal)
            return .cancel(id: CancelID.timer)
        }
        state.endDate = now.addingTimeInterval(TimeInterval(state.remainingSeconds))
        return .run { send in
            for await _ in clock.timer(interval: .seconds(1)) {
                await send(.effect(.timerTicked))
            }
        }
        .cancellable(id: CancelID.timer, cancelInFlight: true)
    }

    /// 남은 시간을 지금 시각에 맞춘다. 0이 되면 타이머를 끝내고 어떻게 끝낼지 묻는다.
    private func syncTimer(_ state: inout State) -> Effect<Action> {
        guard let endDate = state.endDate else { return .none }
        state.remainingSeconds = max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
        guard state.remainingSeconds == 0 else { return .none }
        state.endDate = nil
        state.alert = .restCompleted(goal: state.session.goal)
        return .cancel(id: CancelID.timer)
    }

    // MARK: - 끝내기

    /// 서버에 알리고 화면을 끝낸다. 알리지 못해도 끝낸다. 쉬는 화면에 붙잡아 둘 이유가 없다.
    private func end(_ state: inout State, _ end: Action.Delegate) -> Effect<Action> {
        guard !state.isBusy else { return .none }
        _ = syncTimer(&state)
        state.isBusy = true
        state.endDate = nil
        state.alert = nil
        let reason =
            switch end {
            case .skipped: "skipped"
            case .nextTask: "nextTask"
            case .resumeFlow: "resume_flow"
            }
        let event = AnalyticsEvent.endRestTimer(state.session, reason: reason, elapsedSeconds: state.elapsedSeconds)
        return .merge(
            .cancel(id: CancelID.timer),
            .run { [restID = state.rest?.id, seconds = state.elapsedSeconds, analyticsClient] send in
                if let restID {
                    let result =
                        switch end {
                        case .skipped: await skipFocusRestUseCase.execute(restID)
                        case .nextTask, .resumeFlow: await completeFocusRestUseCase.execute(restID, seconds)
                        }
                    // 서버가 받은 끝만 남긴다.
                    if case .success = result {
                        analyticsClient.track(event)
                    }
                }
                await send(.effect(.endReported(end)))
            }
        )
    }

    private func track(_ event: AnalyticsEvent) -> Effect<Action> {
        .run { _ in
            analyticsClient.track(event)
        }
    }

    private func extend(_ state: inout State) -> Effect<Action> {
        guard !state.isBusy else { return .none }
        // 더 연장할 수 있는지는 서버가 정한다. 서버에 남기지 못한 휴식은 연장할 수 없다.
        guard let rest = state.rest, rest.canExtend else {
            state.toast = Message.cannotExtend
            return .none
        }
        state.isBusy = true
        return .run { send in
            await send(.effect(.extendResponse(extendFocusRestUseCase.execute(rest.id))))
        }
    }
}

extension AlertState where Action == FocusRestFeature.Alert {
    /// 휴식을 끝낼 때. 같은 목표로 이어 갈지, 다른 일을 할지, 더 쉴지 묻는다.
    static func restCompleted(goal: String?) -> Self {
        AlertState {
            TextState("Rest Complete!")
        } actions: {
            ButtonState(action: .resumeFlowTapped) { TextState("Resume Flow") }
            ButtonState(action: .nextTaskTapped) { TextState("Start Next Task") }
            ButtonState(action: .extendTapped) { TextState("☕️ 5m more break") }
        } message: {
            if let goal, !goal.isEmpty {
                TextState("Continue focusing on\n\"\(goal)\"?")
            } else {
                TextState("Ready to focus again?")
            }
        }
    }
}
