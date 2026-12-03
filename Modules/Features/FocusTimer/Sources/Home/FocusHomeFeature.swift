//
//  FocusHomeFeature.swift
//  FocusTimer
//
//  Created by 김영건 on 11/24/26.
//

import Analytics
import BaseFeature
import ComposableArchitecture
import Domain
import Foundation
import WidgetShared

@Reducer
public struct FocusHomeFeature {
    @ObservableState
    public struct State: Equatable {
        /// 고를 수 있는 목표와 시간. 받기 전에는 nil이라 칩 자리만 그려 둔다.
        var suggestions: FocusSuggestions?
        var goal = ""
        var selectedGoal: FocusGoalSuggestion?
        var selectedDuration: FocusDuration?
        /// 시작 요청의 응답을 기다리는 중이다. 그동안 다시 시작하지 않는다.
        var isStarting = false
        /// 이 화면에서 시작한 세션. 있는 동안 다시 시작하지 않는다.
        /// 새로 시작하면 서버가 이 세션을 끝내지 못한 세션으로 보고 정리하기 때문이다.
        var startedSession: FocusSession?
        /// 값이 바뀔 때마다 뷰가 진동한다. 설정에서 햅틱을 껐으면 바꾸지 않는다.
        var startHapticAccessory: Bool = false
        var setting = AppSetting.default
        /// 되찾을지 묻고 있는 지난 세션
        var claimable: FocusSession?
        /// 되찾았거나 "되찾지 않기"로 닫은 세션. 화면이 다시 보여도 같은 세션을 또 묻지 않는다.
        var handledClaimIDs: Set<FocusSession.ID> = []
        /// 화면 아래에 잠깐 띄우는 안내. 뷰가 시간이 지나면 `toastDismissed`로 지운다.
        var toast: String?
        /// 미리 골라 둔 시간을 사용자가 바꿨다. 시작 이벤트에 싣는다.
        var isDurationCustomized = false
        /// 이번에 화면이 보인 뒤로 목표를 건드린 것을 이미 알렸다.
        var hasTrackedGoalInput = false

        var durations: [FocusDuration] {
            suggestions?.durations ?? []
        }

        var hasGoalText: Bool {
            !goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        /// 지금 시작하면 시작 이벤트에 싣는 값
        var startContext: FocusStartContext {
            let titleSource: FocusStartContext.TitleSource =
                selectedGoal != nil ? .reasonChip : hasGoalText ? .custom : .none
            return FocusStartContext(titleSource: titleSource, isTimeCustomized: isDurationCustomized)
        }

        public init() {}
    }

    public enum Action {
        /// 시작한 세션이 끝났다. 집중 화면이 알린 끝난 방법을 부모가 그대로 넘긴다.
        /// 위젯이나 홈 화면 Quick Action에서 바로 시작하려 한다. 마지막으로 시작한 목표와 시간을 쓴다.
        case quickStartRequested
        case sessionEnded(FocusSessionDetailFeature.Action.Delegate)
        /// 세션에 이어진 휴식이 끝났다. 휴식 화면이 알린 끝난 방법을 부모가 그대로 넘긴다.
        case restEnded(FocusRestFeature.Action.Delegate)
        case view(ViewAction)
        case effect(EffectAction)
        case delegate(Delegate)

        /// 사용자가 화면에서 한 일.
        @CasePathable
        public enum ViewAction {
            /// 화면이 보일 때마다 온다. 다른 탭에서 돌아와도 온다.
            case task
            case goalChanged(String)
            case goalSuggestionTapped(FocusGoalSuggestion)
            case durationTapped(FocusDuration)
            case startTapped
            case claimSaveTapped
            case claimDismissed
            case toastDismissed
        }

        /// UseCase 응답.
        @CasePathable
        public enum EffectAction {
            case suggestionsResponse(Result<FocusSuggestions, DomainError>)
            case claimableResponse(Result<[FocusSession], DomainError>)
            case startResponse(Result<FocusSession, DomainError>)
            case claimResponse(FocusSession.ID, Result<Void, DomainError>)
            case settingChanged(AppSetting)
        }

        @CasePathable
        public enum Delegate: Equatable {
            /// 세션이 시작됐다. 집중 화면으로 옮기는 것은 부모가 한다.
            case sessionStarted(FocusSession)
            /// 되찾을지 물을 세션이 없다. 홈 위에 띄운 것이 없어 다른 것을 물어도 된다.
            case readyForPrompt
        }
    }

    /// 사용자에게 보여 주는 안내 문구.
    enum Message {
        static let goalTooLong = "Goal can be up to \(FocusSessionStart.maxGoalLength) characters."
        static let noDurationSelected = "Please select a focus time."
        static let claimSaved = "Saved to your log."
        static let savedOnDevice = "Saved on this device. We'll sync it when you're back online."
        static let alreadyStarted = "Your focus session has already started."
    }

    @Dependency(\.fetchFocusSuggestionsUseCase) var fetchFocusSuggestionsUseCase
    @Dependency(\.fetchClaimableSessionsUseCase) var fetchClaimableSessionsUseCase
    @Dependency(\.startFocusSessionUseCase) var startFocusSessionUseCase
    @Dependency(\.claimFocusSessionUseCase) var claimFocusSessionUseCase
    @Dependency(\.observeSettingUseCase) var observeSettingUseCase
    @Dependency(\.focusWidget) var focusWidget
    @Dependency(\.analyticsClient) var analyticsClient

    enum CancelID {
        case fetchSuggestions
        case fetchClaimable
        case observeSetting
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .quickStartRequested:
                // 이미 시작했거나 시작하는 중이면 그대로 둔다. 화면을 보고 누른 것이 아니라 알리지 않는다.
                guard !state.isStarting, state.startedSession == nil else { return .none }
                state.isStarting = true
                return .run { send in
                    let quickStart = await focusWidget.quickStart()
                    let request = FocusSessionStart(
                        goal: quickStart.goal ?? "",
                        targetDurationSeconds: quickStart.durationSeconds
                    )
                    await send(.effect(.startResponse(start(request, context: .untouched))))
                }

            case let .sessionEnded(end):
                state.startedSession = nil
                switch end {
                case let .completed(outcome):
                    state.goal = ""
                    state.selectedGoal = nil
                    switch outcome {
                    case .recorded: break
                    case .savedOnDevice: state.toast = Message.savedOnDevice
                    }
                case let .abandoned(reason):
                    // 같은 목표로 다시 시작할 수 있게 적은 것을 남겨 둔다.
                    state.toast = reason.title
                case .restRequested:
                    // 여기서도 적은 것을 남겨 둔다. 쉬고 나서 같은 목표로 이어 갈 수 있다.
                    break
                case .feedbackRequested:
                    // 세션이 끝난 것이 아니다. 부모는 이 액션을 넘기지 않는다.
                    break
                }
                return .none

            case let .restEnded(end):
                switch end {
                case .resumeFlow:
                    // 적어 둔 목표와 시간 그대로 다시 시작한다.
                    return startSession(&state)
                case .nextTask, .skipped:
                    state.goal = ""
                    state.selectedGoal = nil
                    return .none
                }

            case .view(let action):
                return viewAction(&state, action)

            case .effect(let action):
                return effectAction(&state, action)

            case .delegate:
                return .none
            }
        }
    }

    // MARK: - View

    private func viewAction(_ state: inout State, _ action: Action.ViewAction) -> Effect<Action> {
        switch action {
        case .task:
            state.hasTrackedGoalInput = false
            return .merge(fetchSuggestions(), fetchClaimable(), observeSetting())

        case let .goalChanged(goal):
            guard changeGoal(&state, to: goal), !state.goal.isEmpty else { return .none }
            return trackGoalInput(&state, fromSuggestion: false)

        case let .goalSuggestionTapped(suggestion):
            selectGoalSuggestion(&state, suggestion)
            return trackGoalInput(&state, fromSuggestion: true)

        case let .durationTapped(duration):
            guard state.selectedDuration != duration else { return .none }
            state.selectedDuration = duration
            state.isDurationCustomized = true
            return track(.selectFocusTime(durationSeconds: duration.seconds))

        case .startTapped:
            if state.setting.hapticEnabled {
                state.startHapticAccessory.toggle()
            }
            // 누른 것을 먼저 남긴다. 시작 이벤트는 세션이 만들어진 뒤에야 나간다.
            let click = AnalyticsEvent.clickStartFocus(
                hasGoalText: state.hasGoalText,
                context: state.startContext,
                targetDurationSeconds: state.selectedDuration?.seconds
            )
            return .merge(track(click), startSession(&state))

        case .claimSaveTapped:
            guard let session = state.claimable else { return .none }
            state.handledClaimIDs.insert(session.id)
            state.claimable = nil
            return claim(session)

        case .claimDismissed:
            if let id = state.claimable?.id {
                state.handledClaimIDs.insert(id)
            }
            state.claimable = nil
            return .none

        case .toastDismissed:
            state.toast = nil
            return .none
        }
    }

    /// 최대 길이를 넘는 입력은 받지 않고 알린다. 받았으면 true를 돌려준다.
    private func changeGoal(_ state: inout State, to input: String) -> Bool {
        guard input.count <= FocusSessionStart.maxGoalLength else {
            state.toast = Message.goalTooLong
            return false
        }
        state.goal = input
        // 고른 추천과 글이 달라지면 더 이상 그 추천을 고른 것이 아니다.
        if input != state.selectedGoal?.goal {
            state.selectedGoal = nil
        }
        return true
    }

    /// 추천을 고르면 목표와 함께 그때 쓴 시간도 고른다. 그 시간이 목록에 없으면 첫 시간을 고른다.
    private func selectGoalSuggestion(_ state: inout State, _ suggestion: FocusGoalSuggestion) {
        state.selectedGoal = suggestion
        state.goal = suggestion.goal
        let matchingDuration = state.durations.first { $0.seconds == suggestion.durationSeconds }
        state.selectedDuration = matchingDuration ?? state.durations.first
    }

    private func startSession(_ state: inout State) -> Effect<Action> {
        guard !state.isStarting else { return .none }
        guard state.startedSession == nil else {
            state.toast = Message.alreadyStarted
            return .none
        }
        // 입력은 최대 길이에서 막지만, 추천으로 고른 목표는 더 길 수 있다.
        guard state.goal.count <= FocusSessionStart.maxGoalLength else {
            state.toast = Message.goalTooLong
            return track(.startFocusBlocked(.invalidGoal, hasGoalText: state.hasGoalText))
        }
        guard let duration = state.selectedDuration else {
            state.toast = Message.noDurationSelected
            return track(.startFocusBlocked(.noTimeSelected, hasGoalText: state.hasGoalText))
        }
        state.isStarting = true
        let request = FocusSessionStart(goal: state.goal, targetDurationSeconds: duration.seconds)
        return .run { [context = state.startContext] send in
            await send(.effect(.startResponse(start(request, context: context))))
        }
    }

    /// 세션을 시작하고 결과를 분석 이벤트로 남긴다. 기기에서 만든 세션과 이어받은 세션도 시작으로 남는다.
    private func start(
        _ request: FocusSessionStart,
        context: FocusStartContext
    ) async -> Result<FocusSession, DomainError> {
        let result = await startFocusSessionUseCase.execute(request)
        switch result {
        case let .success(started):
            if let cleanedUp = started.cleanedUpSession {
                analyticsClient.track(.endFocusSessionZombieCleanup(cleanedUp))
            }
            analyticsClient.track(.startFocusSession(started.session, context: context))
        case .failure(.cancelled):
            break
        case let .failure(error):
            analyticsClient.track(
                .startFocusFailed(reason: error.analyticsReason, targetDurationSeconds: request.targetDurationSeconds)
            )
        }
        return result.map(\.session)
    }

    /// 목표를 건드린 것은 화면이 보일 때마다 한 번만 남긴다.
    private func trackGoalInput(_ state: inout State, fromSuggestion: Bool) -> Effect<Action> {
        guard !state.hasTrackedGoalInput else { return .none }
        state.hasTrackedGoalInput = true
        return track(.inputFocusGoal(fromSuggestion: fromSuggestion))
    }

    private func track(_ event: AnalyticsEvent) -> Effect<Action> {
        .run { _ in
            analyticsClient.track(event)
        }
    }

    // MARK: - Effect

    private func effectAction(_ state: inout State, _ action: Action.EffectAction) -> Effect<Action> {
        switch action {
        case let .suggestionsResponse(.success(suggestions)):
            applySuggestions(&state, suggestions)
            let fallback = suggestions.durationFailure.map {
                track(.suggestionTimesFallback(reason: $0.analyticsReason))
            }
            return .merge(track(.viewHome(history: suggestions.history)), fallback ?? .none)

        case .suggestionsResponse(.failure):
            // 알리지 않는다. 화면이 다시 보이면 또 받는다.
            return .none

        case let .claimableResponse(.success(sessions)):
            let handledIDs = state.handledClaimIDs
            state.claimable = sessions.first { !handledIDs.contains($0.id) }
            return state.claimable == nil ? .send(.delegate(.readyForPrompt)) : .none

        case .claimableResponse(.failure):
            // 묻지 못해도 홈은 그대로 쓸 수 있다. 알리지 않고, 되찾을 세션이 없을 때처럼 넘어간다.
            return .send(.delegate(.readyForPrompt))

        case let .startResponse(.success(session)):
            state.isStarting = false
            state.startedSession = session
            return .merge(rememberQuickStart(session), .send(.delegate(.sessionStarted(session))))

        case let .startResponse(.failure(error)):
            state.isStarting = false
            state.toast = error.failureMessage
            return .none

        case .claimResponse(_, .success):
            state.toast = Message.claimSaved
            return .none

        case let .claimResponse(id, .failure(error)):
            // 남기지 못했으니 다음에 화면이 보이면 다시 묻는다.
            state.handledClaimIDs.remove(id)
            state.toast = error.failureMessage
            return .none

        case let .settingChanged(setting):
            state.setting = setting
            return .none
        }
    }

    /// 고른 시간이 새 목록에 없으면 첫 시간을 고른다. 처음 온 사용자도 바로 시작할 수 있게 한다.
    private func applySuggestions(_ state: inout State, _ suggestions: FocusSuggestions) {
        state.suggestions = suggestions
        let keepsSelection = state.selectedDuration.map { suggestions.durations.contains($0) } ?? false
        if !keepsSelection {
            state.selectedDuration = suggestions.durations.first
        }
    }

    // MARK: - Request

    /// 화면이 사라져 취소되면 `send`가 액션을 버린다.
    private func fetchSuggestions() -> Effect<Action> {
        .run { send in
            await send(.effect(.suggestionsResponse(fetchFocusSuggestionsUseCase.execute())))
        }
        .cancellable(id: CancelID.fetchSuggestions, cancelInFlight: true)
    }

    private func fetchClaimable() -> Effect<Action> {
        .run { send in
            await send(.effect(.claimableResponse(fetchClaimableSessionsUseCase.execute())))
        }
        .cancellable(id: CancelID.fetchClaimable, cancelInFlight: true)
    }

    private func observeSetting() -> Effect<Action> {
        .run { send in
            for await setting in observeSettingUseCase.execute() {
                await send(.effect(.settingChanged(setting)))
            }
        }
        .cancellable(id: CancelID.observeSetting, cancelInFlight: true)
    }

    /// 다음에 위젯에서 바로 시작할 때 이 세션의 목표와 시간을 쓴다. 목표 시간이 없는 세션은 남기지 않는다.
    private func rememberQuickStart(_ session: FocusSession) -> Effect<Action> {
        guard let seconds = session.targetDurationSeconds else { return .none }
        return .run { _ in
            await focusWidget.rememberQuickStart(FocusQuickStart(goal: session.goal, durationSeconds: seconds))
        }
    }

    private func claim(_ session: FocusSession) -> Effect<Action> {
        .run { send in
            let result = await claimFocusSessionUseCase.execute(session.id)
            if case let .success(claimed) = result {
                analyticsClient.track(.claimPastSession(claimed))
            }
            await send(.effect(.claimResponse(session.id, result.map { _ in })))
        }
    }
}
