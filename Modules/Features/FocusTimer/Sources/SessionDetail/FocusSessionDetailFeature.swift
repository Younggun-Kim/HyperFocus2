//
//  FocusSessionDetailFeature.swift
//  FocusTimer
//
//  Created by 김영건 on 11/29/26.
//

import BaseFeature
import ComposableArchitecture
import Domain
import Foundation

@Reducer
public struct FocusSessionDetailFeature {
    @ObservableState
    public struct State: Equatable {
        let session: FocusSession
        /// 목표 시간(초)
        let totalSeconds: Int
        var remainingSeconds: Int
        /// 돌고 있는 타이머가 0이 되는 시각. 멈춰 있으면 nil이다.
        /// 남은 시간은 틱을 세지 않고 이 시각에서 구한다. 앱이 뒤에 있다 돌아와도 어긋나지 않는다.
        var endDate: Date?
        var sheet: Sheet?
        var satisfaction: FocusSatisfaction?
        /// 끝내는 요청의 응답을 기다리는 중이다. 그동안 타이머와 버튼을 받지 않는다.
        var isEnding = false
        /// 화면 아래에 잠깐 띄우는 안내. 뷰가 시간이 지나면 `toastDismissed`로 지운다.
        var toast: String?
        @Presents var alert: AlertState<Alert>?

        var isRunning: Bool { endDate != nil }

        var elapsedSeconds: Int { totalSeconds - remainingSeconds }

        /// 남은 시간의 비율(1 → 0). 목표 시간이 없으면 0이다.
        var progress: Double {
            totalSeconds > 0 ? Double(remainingSeconds) / Double(totalSeconds) : 0
        }

        public init(session: FocusSession) {
            self.session = session
            let totalSeconds = session.targetDurationSeconds ?? 0
            self.totalSeconds = totalSeconds
            self.remainingSeconds = max(0, totalSeconds - session.actualDurationSeconds)
        }
    }

    public enum Sheet: Equatable, Identifiable, Sendable {
        /// 만족도를 고르고 세션을 기록에 남긴다.
        case completed
        /// 그만두는 이유를 고른다.
        case abandonReason

        public var id: Self { self }
    }

    /// 끝낼지 묻는 알림의 버튼이 보내는 액션.
    public enum Alert: Equatable, Sendable {
        case saveTapped
        case resumeTapped
        case discardTapped
    }

    public enum Action {
        case view(ViewAction)
        case effect(EffectAction)
        case alert(PresentationAction<Alert>)
        case delegate(Delegate)

        /// 사용자와 시스템이 화면에 한 일.
        @CasePathable
        public enum ViewAction {
            /// 화면이 보이면 온다. 타이머를 바로 시작한다.
            case task
            case playTapped
            case pauseTapped
            case checkTapped
            case satisfactionTapped(FocusSatisfaction)
            case finishTapped
            case abandonReasonTapped(FocusAbandonReason)
            case sheetDismissed
            case toastDismissed
            /// 앱이 다시 활성 상태가 됐다.
            case sceneActivated
            /// 앱이 뒤로 갔다.
            case sceneBackgrounded
        }

        /// 타이머와 UseCase 응답.
        @CasePathable
        public enum EffectAction {
            case timerTicked
            case completeResponse(Result<FocusCompletionOutcome, DomainError>)
            case abandonResponse(Result<Void, DomainError>)
        }

        @CasePathable
        public enum Delegate: Equatable {
            /// 세션을 기록에 남기고 끝냈다. 서버에 닿지 못했으면 기기에만 남아 있다.
            case completed(FocusCompletionOutcome)
            /// 세션을 그만뒀다.
            case abandoned
        }
    }

    /// 이 시간(초)을 넘겨 집중했으면 끝낼 때 저장을 먼저 권한다.
    static let earlyWrapUpSeconds = 180

    @Dependency(\.pauseFocusSessionUseCase) var pauseFocusSessionUseCase
    @Dependency(\.resumeFocusSessionUseCase) var resumeFocusSessionUseCase
    @Dependency(\.recordFocusProgressUseCase) var recordFocusProgressUseCase
    @Dependency(\.completeFocusSessionUseCase) var completeFocusSessionUseCase
    @Dependency(\.abandonFocusSessionUseCase) var abandonFocusSessionUseCase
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

            case .alert(.presented(.saveTapped)):
                state.sheet = .completed
                return .none

            case .alert(.presented(.resumeTapped)):
                return resume(&state)

            case .alert(.presented(.discardTapped)):
                state.sheet = .abandonReason
                return .none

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
            // 타이머 화면까지 왔다는 것을 먼저 남긴다. 시작만 누르고 떠난 세션과 구분된다.
            return .merge(recordProgress(state), startTimer(&state))

        case .playTapped:
            return resume(&state)

        case .pauseTapped:
            return pause(&state)

        case .checkTapped:
            return askToWrapUp(&state)

        case let .satisfactionTapped(satisfaction):
            // 고른 것을 다시 누르면 고르지 않은 것으로 돌린다.
            state.satisfaction = state.satisfaction == satisfaction ? nil : satisfaction
            return .none

        case .finishTapped:
            return complete(&state)

        case let .abandonReasonTapped(reason):
            return abandon(&state, reason)

        case .sheetDismissed:
            state.sheet = nil
            return .none

        case .toastDismissed:
            state.toast = nil
            return .none

        case .sceneActivated:
            return syncTimer(&state)

        case .sceneBackgrounded:
            // 여기서 앱이 꺼지면 끝을 보고하지 못한다. 그때까지 집중한 시간을 남겨 둔다.
            let sync = syncTimer(&state)
            guard state.isRunning else { return sync }
            return recordProgress(state)
        }
    }

    // MARK: - Effect

    private func effectAction(_ state: inout State, _ action: Action.EffectAction) -> Effect<Action> {
        switch action {
        case .timerTicked:
            return syncTimer(&state)

        case let .completeResponse(.success(outcome)):
            return .send(.delegate(.completed(outcome)))

        case .abandonResponse(.success):
            return .send(.delegate(.abandoned))

        case let .completeResponse(.failure(error)), let .abandonResponse(.failure(error)):
            // 화면에 남긴다. 타이머는 멈춰 있고, 완료 버튼으로 다시 시도할 수 있다.
            state.isEnding = false
            state.toast = error.failureMessage
            return .none
        }
    }

    // MARK: - 타이머

    /// 남은 시간이 없으면 시작하지 않고 완료 시트를 띄운다.
    private func startTimer(_ state: inout State) -> Effect<Action> {
        guard !state.isEnding, !state.isRunning else { return .none }
        guard state.remainingSeconds > 0 else {
            state.sheet = .completed
            return .none
        }
        state.endDate = now.addingTimeInterval(TimeInterval(state.remainingSeconds))
        return .run { send in
            for await _ in clock.timer(interval: .seconds(1)) {
                await send(.effect(.timerTicked))
            }
        }
        .cancellable(id: CancelID.timer, cancelInFlight: true)
    }

    /// 남은 시간을 지금 시각에 맞춘다. 0이 되면 타이머를 끝내고 완료 시트를 띄운다.
    private func syncTimer(_ state: inout State) -> Effect<Action> {
        guard let endDate = state.endDate else { return .none }
        state.remainingSeconds = max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
        guard state.remainingSeconds == 0 else { return .none }
        state.endDate = nil
        state.alert = nil
        state.sheet = .completed
        return .cancel(id: CancelID.timer)
    }

    /// 서버에 알리지 못해도 타이머는 그대로 다시 돈다.
    private func resume(_ state: inout State) -> Effect<Action> {
        let timer = startTimer(&state)
        guard state.isRunning else { return timer }
        return .merge(
            timer,
            .run { [id = state.session.id] _ in
                _ = await resumeFocusSessionUseCase.execute(id)
            }
        )
    }

    /// 서버에 알리지 못해도 타이머는 그대로 멈춘다.
    private func pause(_ state: inout State) -> Effect<Action> {
        let sync = syncTimer(&state)
        guard state.isRunning else { return sync }
        state.endDate = nil
        return .merge(
            .cancel(id: CancelID.timer),
            .run { [id = state.session.id] _ in
                _ = await pauseFocusSessionUseCase.execute(id)
            }
        )
    }

    // MARK: - 끝내기

    /// 타이머를 멈추고 어떻게 끝낼지 묻는다. 남은 시간이 없으면 묻지 않고 완료 시트를 띄운다.
    private func askToWrapUp(_ state: inout State) -> Effect<Action> {
        guard !state.isEnding else { return .none }
        let pause = pause(&state)
        guard state.remainingSeconds > 0 else {
            state.sheet = .completed
            return pause
        }
        state.alert = state.elapsedSeconds > Self.earlyWrapUpSeconds ? .wrapUp : .earlyWrapUp
        return pause
    }

    private func complete(_ state: inout State) -> Effect<Action> {
        guard !state.isEnding else { return .none }
        state.isEnding = true
        state.sheet = nil
        let completion = FocusSessionCompletion(
            actualDurationSeconds: state.elapsedSeconds,
            kind: state.remainingSeconds == 0 ? .timerFinished : .savedEarly,
            satisfaction: state.satisfaction
        )
        return .run { [id = state.session.id] send in
            await send(.effect(.completeResponse(completeFocusSessionUseCase.execute(id, completion))))
        }
    }

    private func abandon(_ state: inout State, _ reason: FocusAbandonReason) -> Effect<Action> {
        guard !state.isEnding else { return .none }
        state.isEnding = true
        state.sheet = nil
        var session = state.session
        session.actualDurationSeconds = state.elapsedSeconds
        return .run { [session] send in
            await send(.effect(.abandonResponse(abandonFocusSessionUseCase.execute(session, reason))))
        }
    }

    /// 결과는 기다리지 않는다. 남기지 못해도 타이머에는 영향이 없다.
    private func recordProgress(_ state: State) -> Effect<Action> {
        .run { [id = state.session.id, seconds = state.elapsedSeconds] _ in
            _ = await recordFocusProgressUseCase.execute(id, seconds)
        }
    }
}
