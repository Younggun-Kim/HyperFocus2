//
//  FocusSessionDetailFeature.swift
//  FocusTimer
//
//  Created by 김영건 on 11/29/26.
//

import Analytics
import BaseFeature
import ComposableArchitecture
import Domain
import Foundation
import WidgetShared

@Reducer
public struct FocusSessionDetailFeature {
    @ObservableState
    public struct State: Equatable {
        /// 목표 시간을 바꾸면 `targetDurationSeconds`가 함께 바뀐다.
        var session: FocusSession
        /// 앱이 꺼지기 전에 하던 세션을 이어받았다. 타이머를 돌리며 서버에 다시 시작을 알린다.
        let isRestored: Bool
        /// 목표 시간(초)
        var totalSeconds: Int
        var remainingSeconds: Int
        /// 돌고 있는 타이머가 0이 되는 시각. 멈춰 있으면 nil이다.
        /// 남은 시간은 틱을 세지 않고 이 시각에서 구한다. 앱이 뒤에 있다 돌아와도 어긋나지 않는다.
        var endDate: Date?
        var sheet: Sheet?
        var satisfaction: FocusSatisfaction?
        /// 끝내는 요청의 응답을 기다리는 중이다. 그동안 타이머와 버튼을 받지 않는다.
        var isEnding = false
        /// 시간이 다 돼 완주를 알아서 보고했다. 한 번만 보낸다.
        var hasReportedTimerFinish = false
        /// 그 보고가 서버 기록에 남았으면 서버가 완료로 인정했는지. 남지 않았으면 nil이다.
        /// 남았으면 완료 시트에서는 만족도를 골랐을 때만 다시 보낸다.
        var recordedAccepted: Bool?
        /// 목표 시간을 바꾸는 요청의 응답을 기다리는 중이다. 그동안 다시 바꾸지 못한다.
        var isChangingTarget = false
        /// 화면 아래에 잠깐 띄우는 안내. 뷰가 시간이 지나면 `toastDismissed`로 지운다.
        var toast: String?
        @Presents var alert: AlertState<Alert>?

        /// 기기 설정. 구독한 값을 받기 전에는 기본값이다.
        var setting = AppSetting.default
        /// 고를 수 있는 소리. 받기 전에는 nil이다.
        var sounds: FocusSounds?
        var backgroundSound: FocusSound?
        var alarmSound: FocusSound?
        /// 기기에 받은 파일. 다 받기 전에는 nil이라 소리가 나지 않는다.
        var backgroundSoundFile: URL?
        var alarmSoundFile: URL?
        /// 이 세션에서 배경음을 켜 두었다. 설정에서 소리를 껐으면 켜 두어도 나지 않는다.
        var isBackgroundSoundOn = true

        /// 잠깐 띄우는 응원. 뷰가 시간이 지나면 `milestoneDismissed`로 지운다.
        var milestone: String?
        /// 이미 응원을 보여 준 분. 같은 분에 다시 보여 주지 않는다.
        var shownMilestoneMinutes: Set<Int>

        var isRunning: Bool { endDate != nil }

        var elapsedSeconds: Int { totalSeconds - remainingSeconds }

        /// 아직 일찍 끝내는 것으로 치는 시간이다. 끝낼 때 저장보다 이어 하기를 먼저 권한다.
        var isEarly: Bool { elapsedSeconds <= FocusSessionDetailFeature.earlyWrapUpSeconds }

        /// 남은 시간의 비율(1 → 0). 목표 시간이 없으면 0이다.
        var progress: Double {
            totalSeconds > 0 ? Double(remainingSeconds) / Double(totalSeconds) : 0
        }

        /// 목표 시간을 바꿀 수 있다. 목표 시간이 없거나 끝난 세션은 바꾸지 못한다.
        var canChangeTarget: Bool {
            session.targetDurationSeconds != nil && !isFinished && remainingSeconds > 0
        }

        /// 새로 고를 수 있는 가장 짧은 목표 시간(초)
        var minimumTargetSeconds: Int {
            FocusSession.minimumTargetSeconds(elapsedSeconds: elapsedSeconds)
        }

        /// 완주를 보고했거나 끝내는 중이다.
        var isFinished: Bool { hasReportedTimerFinish || isEnding }

        /// 배경음이 들릴 수 있는 상태다. 타이머가 돌고 파일을 다 받았을 때 실제로 난다.
        var isBackgroundSoundAudible: Bool { isBackgroundSoundOn && setting.soundEnabled }

        public init(session: FocusSession, isRestored: Bool = false) {
            self.session = session
            self.isRestored = isRestored
            let totalSeconds = session.targetDurationSeconds ?? 0
            self.totalSeconds = totalSeconds
            self.remainingSeconds = max(0, totalSeconds - session.actualDurationSeconds)
            // 이어받은 세션이 이미 지난 분의 응원을 다시 보여 주지 않게 한다.
            let elapsedMinutes = session.actualDurationSeconds / 60
            self.shownMilestoneMinutes = Set(FocusMilestone.minutes.filter { $0 <= elapsedMinutes })
        }
    }

    public enum Sheet: Equatable, Identifiable, Sendable {
        /// 만족도를 고르고 세션을 기록에 남긴다.
        case completed
        /// 그만두는 이유를 고른다.
        case abandonReason
        /// 배경음과 알람을 고른다.
        case soundPicker
        /// 목표 시간을 다시 고른다.
        case targetPicker

        public var id: Self { self }
    }

    /// 끝낼지 묻는 알림의 버튼이 보내는 액션.
    public enum Alert: Equatable, Sendable {
        case saveTapped
        case resumeTapped
        case discardTapped
    }

    public enum Action {
        /// 완료 시트에서 연 피드백 화면이 닫혔다. 부모가 알린다.
        case feedbackEnded(sent: Bool)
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
            /// 배경음을 켜거나 끈다.
            case soundTapped
            case soundPickerTapped
            /// nil이면 "배경음 없음"을 골랐다.
            case backgroundSoundTapped(FocusSound?)
            case alarmSoundTapped(FocusSound)
            case targetTapped
            case targetDurationTapped(FocusDuration)
            case satisfactionTapped(FocusSatisfaction)
            /// 공유 카드를 꺼냈다.
            case shareTapped
            case finishTapped
            /// 세션을 기록에 남기고 이어서 쉰다.
            case restTapped
            case feedbackTapped
            case abandonReasonTapped(FocusAbandonReason)
            case sheetDismissed
            case toastDismissed
            case milestoneDismissed
            /// 앱이 다시 활성 상태가 됐다.
            case sceneActivated
            /// 앱이 뒤로 갔다.
            case sceneBackgrounded
        }

        /// 타이머와 UseCase 응답.
        @CasePathable
        public enum EffectAction {
            case timerTicked
            case settingChanged(AppSetting)
            case soundsResponse(Result<FocusSounds, DomainError>)
            case soundFileResponse(FocusSound, Result<URL, DomainError>)
            case soundPlaybackFailed
            case milestoneResponse(Result<FocusMilestone, DomainError>)
            /// 시간이 다 됐을 때 알아서 보낸 완주 보고의 응답
            case timerFinishReportResponse(Result<FocusCompletionOutcome, DomainError>)
            case completeResponse(Result<FocusCompletionOutcome, DomainError>, thenRest: Bool)
            case abandonResponse(FocusAbandonReason, Result<Void, DomainError>)
            /// `previousSeconds`는 바꾸기 전 목표 시간이다. 실패하면 이 값으로 되돌린다.
            case changeTargetResponse(previousSeconds: Int, Result<Void, DomainError>)
        }

        @CasePathable
        public enum Delegate: Equatable {
            /// 세션을 기록에 남기고 끝냈다. 서버에 닿지 못했으면 기기에만 남아 있다.
            case completed(FocusCompletionOutcome)
            /// 세션을 기록에 남기고 끝냈고, 이어서 쉬기로 했다.
            case restRequested(FocusSession, FocusCompletionOutcome)
            /// 세션을 그만뒀다. 고른 이유를 함께 알린다.
            case abandoned(FocusAbandonReason)
            /// 피드백을 보내려 한다. 닫히면 `feedbackEnded`로 알려 준다.
            case feedbackRequested
        }
    }

    /// 사용자에게 보여 주는 안내 문구.
    enum Message {
        static let soundsLoadFailed = "Couldn't load sounds. Check your connection."
        static let soundPlaybackFailed = "Couldn't play that sound."
        static let soundOffInSettings = "Sound is off in Settings. Turn it on to hear this."
        static let feedbackSent = "Message received! Thanks. 💌"
        static let targetNeedsHeadroom = "Pick a goal a bit longer than your focus so far."
        static let targetChangeRefused = "Can't switch to that right now. Your timer hasn't changed."
        static let targetChangeFailed = "Something went wrong. Your timer hasn't changed."
        static let targetChangeFailedAfterFinish = "Your session wrapped up before the new goal saved."
    }

    /// 이 시간(초)을 넘겨 집중했으면 끝낼 때 저장을 먼저 권한다.
    static let earlyWrapUpSeconds = 180

    @Dependency(\.pauseFocusSessionUseCase) var pauseFocusSessionUseCase
    @Dependency(\.resumeFocusSessionUseCase) var resumeFocusSessionUseCase
    @Dependency(\.recordFocusProgressUseCase) var recordFocusProgressUseCase
    @Dependency(\.changeFocusTargetUseCase) var changeFocusTargetUseCase
    @Dependency(\.completeFocusSessionUseCase) var completeFocusSessionUseCase
    @Dependency(\.abandonFocusSessionUseCase) var abandonFocusSessionUseCase
    @Dependency(\.observeSettingUseCase) var observeSettingUseCase
    @Dependency(\.fetchFocusSoundsUseCase) var fetchFocusSoundsUseCase
    @Dependency(\.fetchFocusSoundFileUseCase) var fetchFocusSoundFileUseCase
    @Dependency(\.selectFocusSoundUseCase) var selectFocusSoundUseCase
    @Dependency(\.fetchFocusMilestoneUseCase) var fetchFocusMilestoneUseCase
    @Dependency(\.claimReviewPromptUseCase) var claimReviewPromptUseCase
    @Dependency(\.audioPlayer) var audioPlayer
    @Dependency(\.systemPrompt) var systemPrompt
    @Dependency(\.focusWidget) var focusWidget
    @Dependency(\.analyticsClient) var analyticsClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date.now) var now

    enum CancelID {
        case timer
        case fetchSounds
        case backgroundSound
        case widget
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .feedbackEnded(sent):
                // 피드백을 열며 닫아 둔 완료 시트로 돌아간다.
                state.sheet = .completed
                if sent {
                    state.toast = Message.feedbackSent
                }
                return .none

            case .view(let action):
                return viewAction(&state, action)

            case .effect(let action):
                return effectAction(&state, action)

            case .alert(.presented(.saveTapped)):
                state.sheet = .completed
                return trackCompletedSheet(state)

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
            // 이어받은 세션은 멈춘 채 남아 있었을 수 있다. 여기서는 타이머가 도니 서버에도 알린다.
            let timer = state.isRestored ? resume(&state) : startTimer(&state)
            return .merge(recordProgress(state), timer, observeSetting(), fetchSounds())

        case .playTapped:
            return resume(&state)

        case .pauseTapped:
            // 이미 멈춰 있으면 남기지 않는다.
            let wasRunning = state.isRunning
            let pause = pause(&state)
            guard wasRunning else { return pause }
            return .merge(pause, track(.sessionPause(state.session, elapsedSeconds: state.elapsedSeconds)))

        case .checkTapped:
            return askToWrapUp(&state)

        case .soundTapped:
            guard state.setting.soundEnabled else {
                // 눌러도 아무 일이 없으면 고장으로 보인다. 왜 안 나는지 알린다.
                state.toast = Message.soundOffInSettings
                return .none
            }
            state.isBackgroundSoundOn.toggle()
            return syncBackgroundSound(state)

        case .soundPickerTapped:
            state.sheet = .soundPicker
            // 목록을 받지 못했으면 시트를 여는 김에 다시 받는다.
            return state.sounds == nil ? fetchSounds() : .none

        case let .backgroundSoundTapped(sound):
            return selectBackgroundSound(&state, sound)

        case let .alarmSoundTapped(sound):
            state.sheet = nil
            state.alarmSound = sound
            state.alarmSoundFile = nil
            return .merge(rememberSound(sound), fetchSoundFile(sound))

        case .targetTapped:
            guard state.canChangeTarget, !state.isChangingTarget else { return .none }
            state.sheet = .targetPicker
            return .none

        case let .targetDurationTapped(duration):
            return changeTarget(&state, to: duration.seconds)

        case let .satisfactionTapped(satisfaction):
            state.satisfaction = satisfaction
            return track(.clickSessionFeedback(satisfaction, session: state.session))

        case .shareTapped:
            return track(.shareFocusCard(state.session, elapsedSeconds: state.elapsedSeconds))

        case .finishTapped:
            return complete(&state, thenRest: false)

        case .restTapped:
            return complete(&state, thenRest: true)

        case .feedbackTapped:
            guard !state.isEnding else { return .none }
            // 시트 위에 다른 화면을 겹쳐 띄울 수 없어 잠시 닫는다. `feedbackEnded`에서 다시 연다.
            state.sheet = nil
            return .send(.delegate(.feedbackRequested))

        case let .abandonReasonTapped(reason):
            return abandon(&state, reason)

        case .sheetDismissed:
            state.sheet = nil
            return .none

        case .toastDismissed:
            state.toast = nil
            return .none

        case .milestoneDismissed:
            state.milestone = nil
            return .none

        case .sceneActivated:
            return syncTimer(&state)

        case .sceneBackgrounded:
            // 여기서 앱이 꺼지면 끝을 보고하지 못한다. 그때까지 집중한 시간을 남겨 둔다.
            let sync = syncTimer(&state)
            guard state.isRunning else { return sync }
            return .merge(
                recordProgress(state),
                track(.sessionBackgrounded(state.session, elapsedSeconds: state.elapsedSeconds))
            )
        }
    }

    // MARK: - Effect

    private func effectAction(_ state: inout State, _ action: Action.EffectAction) -> Effect<Action> {
        switch action {
        case .timerTicked:
            return .merge(syncTimer(&state), cheerIfMilestoneReached(&state))

        case let .settingChanged(setting):
            state.setting = setting
            return syncBackgroundSound(state)

        case let .soundsResponse(.success(sounds)):
            state.sounds = sounds
            state.backgroundSound = sounds.selectedBackground
            state.alarmSound = sounds.selectedAlarm
            return .merge(
                [sounds.selectedBackground, sounds.selectedAlarm].compactMap { $0 }.map(fetchSoundFile)
            )

        case let .soundsResponse(.failure(error)):
            // 취소는 알리지 않는다. 소리 없이도 타이머는 그대로 쓸 수 있다.
            if error.failureMessage != nil {
                state.toast = Message.soundsLoadFailed
            }
            return .none

        case let .soundFileResponse(sound, .success(file)):
            // 받는 동안 다른 소리를 골랐으면 버린다.
            if sound.id == state.backgroundSound?.id, sound.kind == .background {
                state.backgroundSoundFile = file
                return syncBackgroundSound(state)
            }
            if sound.id == state.alarmSound?.id, sound.kind == .alarm {
                state.alarmSoundFile = file
            }
            return .none

        case .soundFileResponse(_, .failure):
            // 알리지 않는다. 다음 세션에서 다시 받는다.
            return .none

        case .soundPlaybackFailed:
            state.toast = Message.soundPlaybackFailed
            return .none

        case let .milestoneResponse(.success(milestone)):
            state.milestone = milestone.message
            return track(.viewMotivationToast(milestone, session: state.session))

        case .milestoneResponse(.failure):
            // 응원은 없어도 된다. 알리지 않는다.
            return .none

        case let .timerFinishReportResponse(result):
            // 알리지 않는다. 기록에 남지 않았으면 완료 시트에서 끝낼 때 다시 보낸다.
            if case let .success(.recorded(accepted)) = result {
                state.recordedAccepted = accepted
            }
            return .none

        case let .completeResponse(.success(outcome), thenRest):
            let end: Action.Delegate =
                thenRest ? .restRequested(state.session, outcome) : .completed(outcome)
            return .run { [satisfaction = state.satisfaction] send in
                await audioPlayer.stopAll()
                await focusWidget.update(.ready)
                // 서버가 완료로 인정한 세션만 좋은 경험으로 센다.
                if outcome == .recorded(accepted: true) {
                    await askAfterCompletion(satisfaction)
                }
                await send(.delegate(end))
            }

        case let .abandonResponse(reason, .success):
            let session = state.session
            let elapsedSeconds = state.elapsedSeconds
            let isEarly = state.isEarly
            return .run { send in
                analyticsClient.track(
                    .clickSessionDiscard(session, reason: reason, elapsedSeconds: elapsedSeconds, isEarly: isEarly)
                )
                analyticsClient.track(.endFocusSessionAbandoned(session, elapsedSeconds: elapsedSeconds))
                await audioPlayer.stopAll()
                await focusWidget.update(.ready)
                await send(.delegate(.abandoned(reason)))
            }

        case .changeTargetResponse(_, .success):
            state.isChangingTarget = false
            return .none

        case let .changeTargetResponse(previousSeconds, .failure(error)):
            state.isChangingTarget = false
            // 끝난 세션의 타이머는 되살리지 않는다. 완주는 이미 새 목표로 보고됐다.
            guard !state.isFinished else {
                if error != .cancelled {
                    state.toast = Message.targetChangeFailedAfterFinish
                }
                return .none
            }
            setTarget(&state, seconds: previousSeconds)
            switch error {
            case .cancelled: break
            case .invalid: state.toast = Message.targetChangeRefused
            default: state.toast = Message.targetChangeFailed
            }
            return updateWidget(state)

        case let .completeResponse(.failure(error), _), let .abandonResponse(_, .failure(error)):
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
            return showTimeUp(&state)
        }
        state.endDate = now.addingTimeInterval(TimeInterval(state.remainingSeconds))
        return .merge(
            .run { send in
                for await _ in clock.timer(interval: .seconds(1)) {
                    await send(.effect(.timerTicked))
                }
            }
            .cancellable(id: CancelID.timer, cancelInFlight: true),
            syncBackgroundSound(state),
            updateWidget(state)
        )
    }

    /// 남은 시간을 지금 시각에 맞춘다. 0이 되면 타이머를 끝내고 완료 시트를 띄운다.
    private func syncTimer(_ state: inout State) -> Effect<Action> {
        guard let endDate = state.endDate else { return .none }
        state.remainingSeconds = max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
        guard state.remainingSeconds == 0 else { return .none }
        state.endDate = nil
        state.alert = nil
        // 보고는 알람과 나란히 보낸다. 알람이 끝나기를 기다리다 앱이 내려가면 보내지 못한다.
        return .merge(.cancel(id: CancelID.timer), ringAlarm(state), updateWidget(state), showTimeUp(&state))
    }

    /// 시간이 다 됐다. 완료 시트를 띄우고 완주를 바로 보고한다.
    /// 시트를 보고 그대로 떠나도 기록에 남는다. 집중한 시간이 없으면 보고하지 않는다.
    private func showTimeUp(_ state: inout State) -> Effect<Action> {
        state.sheet = .completed
        let sheet = trackCompletedSheet(state)
        guard !state.hasReportedTimerFinish, state.elapsedSeconds > 0 else { return sheet }
        state.hasReportedTimerFinish = true
        let completion = FocusSessionCompletion(actualDurationSeconds: state.elapsedSeconds, kind: .timerFinished)
        return .merge(
            sheet,
            .run { [session = state.session] send in
                await send(.effect(.timerFinishReportResponse(completeFocusSessionUseCase.execute(session, completion))))
            }
        )
    }

    /// 서버에 알리지 못해도 타이머는 그대로 다시 돈다.
    private func resume(_ state: inout State) -> Effect<Action> {
        let wasRunning = state.isRunning
        let timer = startTimer(&state)
        guard state.isRunning else { return timer }
        return .merge(
            timer,
            .run { [session = state.session] _ in
                let result = await resumeFocusSessionUseCase.execute(session.id)
                guard !wasRunning, case let .success(resumed) = result else { return }
                analyticsClient.track(.sessionResume(session, elapsedSeconds: resumed?.actualDurationSeconds ?? 0))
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
            syncBackgroundSound(state),
            updateWidget(state),
            .run { [id = state.session.id] _ in
                _ = await pauseFocusSessionUseCase.execute(id)
            }
        )
    }

    // MARK: - 목표 시간

    /// 화면을 먼저 바꾸고 서버에 알린다. 실패하면 `changeTargetResponse`에서 되돌린다.
    private func changeTarget(_ state: inout State, to seconds: Int) -> Effect<Action> {
        guard !state.isChangingTarget else { return .none }
        state.sheet = nil
        guard state.canChangeTarget, let previousSeconds = state.session.targetDurationSeconds,
            seconds != previousSeconds
        else { return .none }
        // 남은 시간이 0이 되는 목표로는 바꾸지 않는다. 멈춰 있으면 완료가 뜨지 않는다.
        guard seconds >= state.minimumTargetSeconds else {
            state.toast = Message.targetNeedsHeadroom
            return .none
        }
        let changed = AnalyticsEvent.changeFocusTime(
            fromSeconds: previousSeconds,
            toSeconds: seconds,
            elapsedSeconds: state.elapsedSeconds,
            isPaused: !state.isRunning
        )
        state.isChangingTarget = true
        setTarget(&state, seconds: seconds)
        return .merge(
            updateWidget(state),
            .run { [id = state.session.id] send in
                let result = await changeFocusTargetUseCase.execute(id, seconds)
                if case .success = result {
                    analyticsClient.track(changed)
                }
                await send(.effect(.changeTargetResponse(previousSeconds: previousSeconds, result)))
            }
        )
    }

    /// 집중한 시간은 그대로 두고 목표 시간과 남은 시간, 끝나는 시각을 함께 옮긴다.
    private func setTarget(_ state: inout State, seconds: Int) {
        let delta = seconds - state.totalSeconds
        state.session.targetDurationSeconds = seconds
        state.totalSeconds = seconds
        state.remainingSeconds = max(0, state.remainingSeconds + delta)
        state.endDate = state.endDate?.addingTimeInterval(TimeInterval(delta))
    }

    // MARK: - 위젯

    /// 홈 화면 위젯과 Live Activity를 타이머에 맞춘다. 세션이 끝나 화면을 닫을 때는 `ready`로 돌린다.
    private func updateWidget(_ state: State) -> Effect<Action> {
        let widgetState = state.widgetState(now: now)
        return .run { _ in
            await focusWidget.update(widgetState)
        }
        // 시작과 멈춤이 겹치면 마지막 것만 남긴다.
        .cancellable(id: CancelID.widget, cancelInFlight: true)
    }

    // MARK: - 소리

    private func selectBackgroundSound(_ state: inout State, _ sound: FocusSound?) -> Effect<Action> {
        state.sheet = nil
        guard let sound else {
            // 고른 소리는 남겨 둔다. 다시 켜면 마지막에 고른 소리로 돌아간다.
            state.isBackgroundSoundOn = false
            return syncBackgroundSound(state)
        }
        guard state.setting.soundEnabled else {
            state.toast = Message.soundOffInSettings
            return .none
        }
        state.isBackgroundSoundOn = true
        guard sound != state.backgroundSound else {
            return .merge(syncBackgroundSound(state), track(.backgroundSoundSelected))
        }
        state.backgroundSound = sound
        state.backgroundSoundFile = nil
        // 새 파일을 받을 때까지 이전 소리는 멈춘다.
        return .merge(
            syncBackgroundSound(state),
            rememberSound(sound),
            fetchSoundFile(sound),
            track(.backgroundSoundSelected)
        )
    }

    /// 배경음을 지금 상태에 맞춘다. 타이머가 돌고, 켜져 있고, 파일을 받았을 때만 튼다.
    private func syncBackgroundSound(_ state: State) -> Effect<Action> {
        let file = state.isRunning && state.isBackgroundSoundAudible ? state.backgroundSoundFile : nil
        return .run { send in
            guard let file else {
                await audioPlayer.stopBackground()
                return
            }
            do {
                try await audioPlayer.playBackground(file)
            } catch {
                await send(.effect(.soundPlaybackFailed))
            }
        }
        // 켜고 끄기가 겹치면 마지막 것만 남긴다.
        .cancellable(id: CancelID.backgroundSound, cancelInFlight: true)
    }

    /// 배경음을 멈추고, 설정에서 알람을 켜 두었으면 울린다.
    private func ringAlarm(_ state: State) -> Effect<Action> {
        let file = state.setting.alarmEnabled ? state.alarmSoundFile : nil
        return .run { _ in
            await audioPlayer.stopBackground()
            if let file {
                try? await audioPlayer.playAlarm(file)
            }
        }
        .cancellable(id: CancelID.backgroundSound, cancelInFlight: true)
    }

    private func observeSetting() -> Effect<Action> {
        .run { send in
            for await setting in observeSettingUseCase.execute() {
                await send(.effect(.settingChanged(setting)))
            }
        }
    }

    private func fetchSounds() -> Effect<Action> {
        .run { send in
            await send(.effect(.soundsResponse(fetchFocusSoundsUseCase.execute())))
        }
        .cancellable(id: CancelID.fetchSounds, cancelInFlight: true)
    }

    private func fetchSoundFile(_ sound: FocusSound) -> Effect<Action> {
        .run { send in
            await send(.effect(.soundFileResponse(sound, fetchFocusSoundFileUseCase.execute(sound))))
        }
    }

    /// 결과는 기다리지 않는다. 남기지 못하면 다음 세션에서 목록의 첫 소리로 돌아갈 뿐이다.
    private func rememberSound(_ sound: FocusSound) -> Effect<Action> {
        .run { _ in
            _ = await selectFocusSoundUseCase.execute(sound)
        }
    }

    // MARK: - 응원

    /// 정해 둔 분에 처음 닿았으면 응원을 받아 온다.
    private func cheerIfMilestoneReached(_ state: inout State) -> Effect<Action> {
        guard
            state.isRunning,
            let minute = FocusMilestone.minute(reachedAt: state.elapsedSeconds),
            state.shownMilestoneMinutes.insert(minute).inserted
        else { return .none }
        return .run { [id = state.session.id] send in
            await send(.effect(.milestoneResponse(fetchFocusMilestoneUseCase.execute(id, minute))))
        }
    }

    // MARK: - 끝내기

    /// 타이머를 멈추고 어떻게 끝낼지 묻는다. 남은 시간이 없으면 묻지 않고 완료 시트를 띄운다.
    /// 돌던 타이머를 멈췄으면 멈춤도 남긴다.
    private func askToWrapUp(_ state: inout State) -> Effect<Action> {
        guard !state.isEnding else { return .none }
        let wasRunning = state.isRunning
        let pause = pause(&state)
        guard state.remainingSeconds > 0 else {
            return .merge(pause, showTimeUp(&state))
        }
        state.alert = state.isEarly ? .earlyWrapUp : .wrapUp
        let alert = AnalyticsEvent.viewStopAlert(
            state.session,
            elapsedSeconds: state.elapsedSeconds,
            isEarly: state.isEarly
        )
        guard wasRunning else { return .merge(pause, track(alert)) }
        let sessionPause = AnalyticsEvent.sessionPause(state.session, elapsedSeconds: state.elapsedSeconds)
        return .merge(
            pause,
            .run { _ in
                analyticsClient.track(alert)
                analyticsClient.track(sessionPause)
            }
        )
    }

    private func complete(_ state: inout State, thenRest: Bool) -> Effect<Action> {
        guard !state.isEnding else { return .none }
        state.isEnding = true
        state.sheet = nil
        // 이미 서버 기록에 남은 세션은 만족도를 골랐을 때만 그것을 남기려고 다시 보낸다.
        let recorded = state.recordedAccepted.map(FocusCompletionOutcome.recorded(accepted:))
        if let recorded, state.satisfaction == nil {
            return .send(.effect(.completeResponse(.success(recorded), thenRest: thenRest)))
        }
        let completion = FocusSessionCompletion(
            actualDurationSeconds: state.elapsedSeconds,
            kind: state.remainingSeconds == 0 ? .timerFinished : .savedEarly,
            satisfaction: state.satisfaction
        )
        return .run { [session = state.session] send in
            let result = await completeFocusSessionUseCase.execute(session, completion)
            // 만족도를 남기지 못했어도 세션은 이미 기록돼 있다.
            await send(.effect(.completeResponse(recorded.map { .success($0) } ?? result, thenRest: thenRest)))
        }
    }

    private func abandon(_ state: inout State, _ reason: FocusAbandonReason) -> Effect<Action> {
        guard !state.isEnding else { return .none }
        state.isEnding = true
        state.sheet = nil
        var session = state.session
        session.actualDurationSeconds = state.elapsedSeconds
        return .run { [session] send in
            await send(.effect(.abandonResponse(reason, abandonFocusSessionUseCase.execute(session, reason))))
        }
    }

    /// 앱 리뷰를 물을 차례면 묻고, 아니면 알림 권한을 묻는다.
    /// 시스템 물음 두 개가 잇달아 뜨면 둘 다 읽지 않고 닫게 된다.
    private func askAfterCompletion(_ satisfaction: FocusSatisfaction?) async {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        guard case let .success(decision) = await claimReviewPromptUseCase.execute(satisfaction, version) else {
            await askNotificationPermission()
            return
        }
        guard decision.shouldPrompt else {
            // 묻지 않은 것도 이유와 함께 남긴다. 한 번도 뜨지 않을 때 어디서 막혔는지 알 수 있다.
            analyticsClient.track(.requestAppReview(decision, isRequested: false))
            await askNotificationPermission()
            return
        }
        let isRequested = await systemPrompt.requestReview()
        analyticsClient.track(.requestAppReview(decision, isRequested: isRequested))
    }

    /// 답은 화면이 닫힌 뒤에 올 수 있다. 그때도 남기도록 Client를 값으로 잡아 둔다.
    private func askNotificationPermission() async {
        await systemPrompt.requestNotificationPermission { [analyticsClient] result in
            switch result {
            case let .decided(isAllowed):
                // 이미 답한 것은 이벤트로 남기면 세션을 끝낼 때마다 쌓인다. 사용자 속성만 맞춘다.
                analyticsClient.setUserProperties(.notificationPermission(isAllowed: isAllowed))
            case let .answered(isAllowed):
                analyticsClient.setUserProperties(.notificationPermission(isAllowed: isAllowed))
                analyticsClient.track(.grantNotificationPermission(status: isAllowed ? "allowed" : "denied"))
            case .failed:
                analyticsClient.track(.grantNotificationPermission(status: "error"))
            }
        }
    }

    // MARK: - 분석

    private func trackCompletedSheet(_ state: State) -> Effect<Action> {
        track(
            .viewSessionCompletedSheet(state.session, elapsedSeconds: state.elapsedSeconds, isEarly: state.isEarly)
        )
    }

    private func track(_ event: AnalyticsEvent) -> Effect<Action> {
        .run { _ in
            analyticsClient.track(event)
        }
    }

    /// 결과는 기다리지 않는다. 남기지 못해도 타이머에는 영향이 없다.
    private func recordProgress(_ state: State) -> Effect<Action> {
        .run { [id = state.session.id, seconds = state.elapsedSeconds] _ in
            _ = await recordFocusProgressUseCase.execute(id, seconds)
        }
    }
}

private extension FocusSessionDetailFeature.State {
    /// 타이머가 돌면 카운트다운, 시간이 다 됐으면 완료, 그 밖에는 멈춤이다.
    func widgetState(now: Date) -> FocusWidgetState {
        let session = FocusWidgetSession(id: session.id, goal: session.goal, totalSeconds: totalSeconds)
        if let endDate {
            return .countingDown(session, endDate: endDate)
        }
        return remainingSeconds == 0 ? .completed(at: now) : .paused(session, remainingSeconds: remainingSeconds)
    }
}
