import Analytics
import BaseFeature
import ComposableArchitecture
import Splash
import FocusTimer
import SessionLog
import Setting
import Survey
import Domain
import Foundation
import WidgetShared


@Reducer
struct RootFeature {

    /// 기록 탭 NavigationStack에 쌓이는 화면.
    /// SessionLog와 Setting을 모두 아는 곳은 App뿐이라 여기서 정의한다.
    @Reducer
    enum LogPath {
        case setting(SettingFeature)
    }

    /// 메인 위를 덮는 집중 흐름의 화면. 집중이 끝나고 쉬기로 하면 휴식 화면으로 바뀐다.
    @Reducer
    enum Focus {
        case session(FocusSessionDetailFeature)
        case rest(FocusRestFeature)
    }

    /// 업데이트 알림 버튼이 보내는 액션.
    enum Alert: Equatable {
        case updateTapped
        case laterTapped
    }

    enum Tab: Equatable {
        case timer
        case log
    }

    @ObservableState
    struct State: Equatable {
        var selectedTab = Tab.timer
        var splash = SplashFeature.State()
        var timer = FocusHomeFeature.State()
        var log = SessionLogHomeFeature.State()
        var logPath = StackState<LogPath.State>()
        var survey = SurveyFeature.State()

        /// 스플래시 연출이 끝났다.
        var isSplashFinished = false
        /// 첫 로그인 확인이 끝났다. 실패로 끝난 경우도 포함한다.
        var isSignInChecked = false
        /// 로그인 확인에 실패했다. 앱이 다시 활성화되거나 네트워크가 다시 이어지면 한 번 더 시도한다.
        var needsSignInRetry = false
        /// 업데이트 확인이 끝났다. 확인에 실패했거나 권장 업데이트를 미룬 경우도 포함한다.
        /// 강제 업데이트면 끝나지 않아 메인으로 넘어가지 않는다.
        var isUpdateChecked = false
        /// 서버가 권하거나 요구한 업데이트. 스플래시가 끝나면 알림으로 띄운다.
        var pendingUpdate: AppUpdate?
        /// 앱을 켠 뒤 진행 중인 집중 세션을 찾아봤다. 켤 때 한 번만 찾는다.
        var isFocusRestoreChecked = false
        /// 위젯이나 Quick Action이 바로 시작해 달라고 했다. 메인으로 넘어가면 시작한다.
        var hasPendingQuickStart = false
        /// 이번 실행에서 앱을 켜다 실패한 횟수. 분석 이벤트에 싣는다.
        var launchFailureCount = 0
        /// 분석 이벤트로 이미 남긴 세션 완료. 같은 세션을 만족도를 골라 다시 끝내도 한 번만 남긴다.
        var trackedCompletions: Set<TrackedCompletion> = []
        @Presents var alert: AlertState<Alert>?
        /// 진행 중인 집중 화면이나 휴식 화면. 있는 동안 메인 위를 덮는다.
        @Presents var focus: Focus.State?
        /// 집중 화면에서 연 피드백 화면. 집중 화면 위에 띄운다.
        @Presents var feedback: FeedbackFeature.State?
        /// 지금 로그인된 계정. 아직 불러오지 못했으면 nil이다.
        /// 설정 화면이 같은 참조를 받아, 여기서 바꾸면 그 화면에도 반영된다.
        @Shared var profile: Profile?

        init() {
            _profile = Shared(value: nil)
        }

        /// 스플래시를 보여 줄지. 연출, 첫 로그인 확인, 업데이트 확인이 모두 끝나야 메인으로 넘어간다.
        /// 메인 화면의 요청이 토큰 없이 나가지 않게 로그인 확인을 기다린다.
        var isLaunching: Bool {
            !isSplashFinished || !isSignInChecked || !isUpdateChecked
        }
    }

    /// 세션 하나가 끝나며 남기는 분석 이벤트의 갈래. 갈래마다 한 번만 남긴다.
    struct TrackedCompletion: Hashable {
        enum Phase: Hashable {
            /// 서버에 닿지 못해 기기에 남겼다.
            case deferred
            /// 서버 기록에 남았거나 버려져, 더 보낼 것이 없다.
            case settled
        }

        var sessionID: FocusSession.ID
        var phase: Phase
    }

    enum Action {
        case view(ViewAction)
        case effect(EffectAction)
        case splash(SplashFeature.Action)
        case timer(FocusHomeFeature.Action)
        case log(SessionLogHomeFeature.Action)
        case logPath(StackActionOf<LogPath>)
        case survey(SurveyFeature.Action)
        case alert(PresentationAction<Alert>)
        case focus(PresentationAction<Focus.Action>)
        case feedback(PresentationAction<FeedbackFeature.Action>)

        /// 사용자와 시스템이 화면에 한 일.
        @CasePathable
        enum ViewAction {
            case onAppear
            /// 화면이 살아 있는 동안 이어지는 일(세션 만료, 네트워크 재연결 구독)과 업데이트 확인을 시작한다.
            case task
            case tabSelected(Tab)
            /// 앱이 다시 활성 상태가 됐다.
            case sceneActivated
            /// 위젯이나 Live Activity가 앱을 열었다.
            case urlOpened(URL)
            /// 홈 화면 Quick Action으로 바로 시작해 달라고 했다.
            case quickActionTapped
            /// 시스템이 푸시 토큰을 줬다. 앱을 켤 때마다 온다.
            case pushTokenReceived(String)
            /// 앱을 보고 있을 때 푸시 알림이 왔다. `type`은 서버가 정한 알림의 종류다.
            case notificationReceived(type: String)
            /// 푸시 알림을 눌러 앱을 열었다.
            case notificationOpened(type: String)
        }

        /// UseCase 응답.
        @CasePathable
        enum EffectAction {
            case fetchProfileResponse(Result<Profile, DomainError>)
            case checkAppUpdateResponse(Result<AppUpdate, DomainError>)
            /// refresh token이 거절돼 토큰이 지워졌다.
            case sessionExpired
            /// 네트워크가 끊겼다가 다시 이어졌다.
            case networkReconnected
            /// 앱이 꺼지기 전에 하던 집중 세션을 찾았다.
            case focusSessionRestored(FocusSession)
            /// 세션 완료 한 건에 생긴 일. 집중 화면에서 끝낸 것도, 나중에 동기화한 것도 여기로 온다.
            case focusCompletionReported(FocusCompletionReport)
        }
    }

    @Dependency(\.ensureSignedInUseCase) var ensureSignedInUseCase
    @Dependency(\.fetchProfileUseCase) var fetchProfileUseCase
    @Dependency(\.observeSessionExpiredUseCase) var observeSessionExpiredUseCase
    @Dependency(\.observeNetworkReconnectedUseCase) var observeNetworkReconnectedUseCase
    @Dependency(\.checkAppUpdateUseCase) var checkAppUpdateUseCase
    @Dependency(\.syncSettingUseCase) var syncSettingUseCase
    @Dependency(\.syncFocusCompletionsUseCase) var syncFocusCompletionsUseCase
    @Dependency(\.fetchCurrentFocusSessionUseCase) var fetchCurrentFocusSessionUseCase
    @Dependency(\.observeFocusCompletionReportsUseCase) var observeFocusCompletionReportsUseCase
    @Dependency(\.registerPushTokenUseCase) var registerPushTokenUseCase
    @Dependency(\.syncPushTokenUseCase) var syncPushTokenUseCase
    @Dependency(\.fetchInternalTrafficUseCase) var fetchInternalTrafficUseCase
    @Dependency(\.openURL) var openURL
    @Dependency(\.analyticsClient) var analyticsClient

    /// 서버가 스토어 주소를 주지 않았을 때 여는 App Store 페이지. 환경과 상관없이 같다.
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6756012439")!

    enum CancelID {
        case signIn
        case restoreFocus
    }

    var body: some ReducerOf<Self> {
        Scope(state: \.splash, action: \.splash) { SplashFeature() }
        Scope(state: \.timer, action: \.timer) { FocusHomeFeature() }
        Scope(state: \.log, action: \.log) { SessionLogHomeFeature() }
        Scope(state: \.survey, action: \.survey) { SurveyFeature() }

        Reduce { state, action in
            switch action {
            case .view(let action):
                return viewAction(&state, action)

            case .effect(let action):
                return effectAction(&state, action)

            case .splash(.delegate(.finished)):
                state.isSplashFinished = true
                state.presentUpdateAlertIfNeeded()
                return .none

            case .alert(.presented(.updateTapped)):
                guard let update = state.pendingUpdate else { return .none }
                if update.policy == .required {
                    // 업데이트하기 전에는 들어갈 수 없다. 스토어에서 그냥 돌아와도 알림이 다시 보인다.
                    state.alert = .requiredUpdate
                } else {
                    state.isUpdateChecked = true
                }
                return .run { _ in
                    await openURL(update.storeURL ?? Self.appStoreURL)
                }

            case .alert(.presented(.laterTapped)):
                state.isUpdateChecked = true
                return .none

            case .log(.delegate(.settingTapped)):
                state.logPath.append(.setting(SettingFeature.State(profile: state.$profile)))
                return .none

            case .log(.delegate(.startFocusTapped)):
                state.selectedTab = .timer
                return .none

            case let .logPath(.element(id: _, action: .setting(.delegate(.accountChanged(profile))))):
                // 설정 화면이 새 프로필을 받아 왔으면 그대로 쓰고, 받지 못했으면 여기서 다시 불러온다.
                guard let profile else { return fetchProfile() }
                state.$profile.withLock { $0 = profile }
                return accountReady(profile)

            case .logPath(.element(id: _, action: .setting(.delegate(.logout)))):
                state.resetForLogout()
                // 토큰이 지워졌으니 익명 계정을 다시 받는다.
                return .concatenate(forgetAnalyticsUser(), ensureSignedIn())

            case let .timer(.delegate(.sessionStarted(session))):
                state.focus = .session(FocusSessionDetailFeature.State(session: session))
                // 찾던 설문이 있어도 집중 화면 위에는 띄우지 않는다.
                return .send(.survey(.cancelCheck))

            case .timer(.delegate(.readyForPrompt)):
                // 집중 화면이 덮고 있으면 찾지 않는다. 홈이 다시 보일 때 찾는다.
                guard state.focus == nil else { return .none }
                return .send(.survey(.check))

            case let .focus(.presented(.session(.delegate(end)))):
                switch end {
                case let .completed(outcome):
                    state.focus = nil
                    // 서버에 남았으면 방금 남긴 기록을 볼 수 있게 기록 탭으로 옮긴다.
                    // 기기에만 남았으면 기록 탭에는 아직 없으므로 타이머 탭에 둔다.
                    if case .recorded = outcome {
                        state.selectedTab = .log
                    }
                case .abandoned:
                    state.focus = nil
                case let .restRequested(session, _):
                    state.focus = .rest(FocusRestFeature.State(session: session))
                case .feedbackRequested:
                    state.feedback = FeedbackFeature.State()
                    return .none
                }
                return .send(.timer(.sessionEnded(end)))

            case let .focus(.presented(.rest(.delegate(end)))):
                state.focus = nil
                return .send(.timer(.restEnded(end)))

            case .feedback(.presented(.delegate(.sent))):
                state.feedback = nil
                return feedbackEnded(state, sent: true)

            case .feedback(.dismiss):
                return feedbackEnded(state, sent: false)

            case .splash, .timer, .log, .logPath, .survey, .alert, .focus, .feedback:
                return .none
            }
        }
        .forEach(\.logPath, action: \.logPath)
        .ifLet(\.$alert, action: \.alert)
        .ifLet(\.$focus, action: \.focus)
        .ifLet(\.$feedback, action: \.feedback) { FeedbackFeature() }

        // 스플래시가 끝나는 길이 여럿이라, 미뤄 둔 빠른 시작은 액션마다 메인에 들어왔는지 보고 시작한다.
        Reduce { state, _ in
            startPendingQuickStart(&state)
        }
    }

    // MARK: - View

    private func viewAction(_ state: inout State, _ action: Action.ViewAction) -> Effect<Action> {
        switch action {
        case .onAppear:
            return ensureSignedIn()

        case .task:
            return .merge(
                observeSessionExpired(),
                observeNetworkReconnected(),
                observeFocusCompletionReports(),
                checkAppUpdate(),
                markInternalTraffic()
            )

        case .sceneActivated:
            if state.needsSignInRetry {
                return retryPendingSignIn(&state)
            }
            // 다른 기기에서 바꾼 값을 받고, 오프라인에서 바꾼 값과 끝낸 세션을 보낸다.
            guard let profile = state.profile else { return .none }
            return .merge(syncSetting(profile), syncFocusCompletions())

        case let .tabSelected(tab):
            guard state.selectedTab != tab else { return .none }
            state.selectedTab = tab
            return track(.viewTab(tab))

        case let .urlOpened(url):
            // 진행 중인 세션을 보여 달라는 주소(`detail`)는 앱이 열리는 것으로 충분하다.
            guard FocusDeepLink(url: url) == .start else { return .none }
            state.hasPendingQuickStart = true
            return track(.appLaunched(source: "widget"))

        case .quickActionTapped:
            // 위젯을 눌렀을 때와 같은 길로 시작한다.
            state.hasPendingQuickStart = true
            return track(.appLaunched(source: "quick_action"))

        case let .pushTokenReceived(token):
            // 결과는 기다리지 않는다. 로그인 전이라 등록하지 못해도 계정이 정해지면 다시 등록한다.
            return .run { _ in
                _ = await registerPushTokenUseCase.execute(token)
            }

        case let .notificationReceived(type):
            return track(.notificationReceived(type: type))

        case let .notificationOpened(type):
            return .merge(track(.notificationOpened(type: type)), track(.appLaunched(source: "notification")))
        }
    }

    /// 마지막으로 쓴 목표와 시간으로 세션을 바로 시작한다. 집중 화면이나 휴식 화면이 떠 있으면 그대로 둔다.
    private func startPendingQuickStart(_ state: inout State) -> Effect<Action> {
        guard state.hasPendingQuickStart, !state.isLaunching else { return .none }
        state.hasPendingQuickStart = false
        guard state.focus == nil else { return .none }
        state.selectedTab = .timer
        // 새로 시작하기로 했으니 하던 세션을 찾아 띄우지 않는다. 남은 세션은 시작하면서 정리된다.
        state.isFocusRestoreChecked = true
        return .merge(.cancel(id: CancelID.restoreFocus), .send(.timer(.quickStartRequested)))
    }

    // MARK: - Effect

    private func effectAction(_ state: inout State, _ action: Action.EffectAction) -> Effect<Action> {
        switch action {
        case let .fetchProfileResponse(result):
            // 실패해도 메인으로 넘긴다. 타이머는 서버 없이도 쓸 수 있다.
            state.isSignInChecked = true
            switch result {
            case let .success(profile):
                state.$profile.withLock { $0 = profile }
                // 세션 도중 앱이 꺼졌으면 집중 화면으로 돌아간다. 계정이 바뀔 때마다 찾지는 않는다.
                let restoresFocus = !state.isFocusRestoreChecked
                state.isFocusRestoreChecked = true
                return accountReady(profile, restoresFocus: restoresFocus)
            case let .failure(error):
                state.needsSignInRetry = true
                return trackLaunchFailure(&state, stage: "login", error)
            }

        case let .checkAppUpdateResponse(result):
            switch result {
            case let .success(update) where update.policy != .upToDate:
                state.pendingUpdate = update
                state.presentUpdateAlertIfNeeded()
            case .success:
                state.isUpdateChecked = true
            case let .failure(error):
                // 확인에 실패하면 막지 않는다. 강제 업데이트인지는 서버가 답했을 때만 알 수 있고,
                // 스플래시에 가둬 두면 오프라인으로 처음 연 사용자는 로고만 보다 떠난다.
                state.isUpdateChecked = true
                return trackLaunchFailure(&state, stage: "version_check", error)
            }
            return .none

        case .sessionExpired:
            // 로그아웃과 같은 흐름이다. 보던 계정 화면을 닫고 익명 계정으로 다시 시작한다.
            state.resetForLogout()
            return .concatenate(forgetAnalyticsUser(), ensureSignedIn())

        case .networkReconnected:
            return retryPendingSignIn(&state)

        case let .focusSessionRestored(session):
            // 응답을 기다리는 사이 새 세션을 시작했으면 그 화면을 그대로 둔다.
            guard state.focus == nil else { return .none }
            state.selectedTab = .timer
            state.focus = .session(FocusSessionDetailFeature.State(session: session, isRestored: true))
            return .send(.survey(.cancelCheck))

        case let .focusCompletionReported(report):
            let phase: TrackedCompletion.Phase = if case .deferred = report.event { .deferred } else { .settled }
            let key = TrackedCompletion(sessionID: report.sessionID, phase: phase)
            guard state.trackedCompletions.insert(key).inserted else { return .none }
            return .run { _ in
                for event in AnalyticsEvent.focusCompletion(report) {
                    analyticsClient.track(event)
                }
            }
        }
    }

    /// 피드백 화면이 닫혔다고 집중 화면에 알린다. 그 사이 집중 화면이 닫혔으면 알리지 않는다.
    private func feedbackEnded(_ state: State, sent: Bool) -> Effect<Action> {
        guard case .session = state.focus else { return .none }
        return .send(.focus(.presented(.session(.feedbackEnded(sent: sent)))))
    }

    /// 로그인을 확인하고 이어서 프로필을 불러온다. 어느 쪽이 실패해도 그 에러를 그대로 전한다.
    private func ensureSignedIn() -> Effect<Action> {
        .run { send in
            switch await ensureSignedInUseCase.execute() {
            case .success:
                await send(.effect(.fetchProfileResponse(fetchProfileUseCase.execute())))
            case let .failure(error):
                await send(.effect(.fetchProfileResponse(.failure(error))))
            }
        }
        // 로그아웃과 세션 만료가 겹쳐도 익명 로그인은 한 번만 보낸다.
        .cancellable(id: CancelID.signIn, cancelInFlight: true)
    }

    /// 계정이 정해지면 그 계정의 데이터를 맞춰 둔다.
    private func accountReady(_ profile: Profile, restoresFocus: Bool = false) -> Effect<Action> {
        .merge(
            identifyAnalyticsUser(profile),
            // 기록 탭을 처음 열 때 빈 화면이 보이지 않게 미리 받아 둔다.
            .send(.log(.prefetch)),
            syncSetting(profile),
            syncPushToken(),
            // 진행 중인 세션을 찾을 때는 남은 완료도 함께 보내므로 따로 보내지 않는다.
            restoresFocus ? restoreFocusSession() : syncFocusCompletions()
        )
    }

    /// 이후의 이벤트가 이 계정의 것으로 남게 한다.
    private func identifyAnalyticsUser(_ profile: Profile) -> Effect<Action> {
        .run { _ in
            analyticsClient.setUserID(profile.userId)
            analyticsClient.setUserProperties([
                AnalyticsUserProperty.accountType: profile.isAppleUser ? "apple" : "guest",
            ])
        }
    }

    /// 로그아웃한 뒤의 이벤트가 이전 계정에 붙지 않게 한다. 새 계정을 받기 전에 끝나야 한다.
    private func forgetAnalyticsUser() -> Effect<Action> {
        .run { _ in
            analyticsClient.setUserID(nil)
        }
    }

    private func trackLaunchFailure(_ state: inout State, stage: String, _ error: DomainError) -> Effect<Action> {
        guard error != .cancelled else { return .none }
        state.launchFailureCount += 1
        return track(
            .appLaunchBlocked(stage: stage, reason: error.analyticsReason, attempt: state.launchFailureCount)
        )
    }

    private func track(_ event: AnalyticsEvent) -> Effect<Action> {
        .run { _ in
            analyticsClient.track(event)
        }
    }

    /// 내부 테스터로 표시한 기기도 실사용 지표에서 걸러 볼 수 있게 사용자 속성을 맞춘다.
    private func markInternalTraffic() -> Effect<Action> {
        .run { _ in
            guard case let .success(isInternal) = await fetchInternalTrafficUseCase.execute() else { return }
            analyticsClient.setUserProperties([AnalyticsUserProperty.isInternal: .bool(isInternal)])
        }
    }

    /// 진행 중인 세션이 없거나 찾지 못하면 아무 일도 하지 않는다. 홈에서 그대로 새로 시작할 수 있다.
    private func restoreFocusSession() -> Effect<Action> {
        .run { send in
            guard case let .success(session) = await fetchCurrentFocusSessionUseCase.execute() else { return }
            await send(.effect(.focusSessionRestored(session)))
        }
        .cancellable(id: CancelID.restoreFocus)
    }

    /// 결과는 기다리지 않는다. 보내지 못한 것은 기기에 남아 다음 활성화 때 다시 보낸다.
    private func syncFocusCompletions() -> Effect<Action> {
        .run { _ in
            _ = await syncFocusCompletionsUseCase.execute()
        }
    }

    /// 결과는 기다리지 않는다. 이 계정으로 알림이 오게 기기의 토큰을 다시 등록한다.
    private func syncPushToken() -> Effect<Action> {
        .run { _ in
            _ = await syncPushTokenUseCase.execute()
        }
    }

    /// 결과는 기다리지 않는다. 맞춘 값은 설정을 구독하는 화면에 전달되고, 실패하면 다음 활성화 때 다시 맞춘다.
    private func syncSetting(_ profile: Profile) -> Effect<Action> {
        .run { _ in
            _ = await syncSettingUseCase.execute(profile.userId)
        }
    }

    private func checkAppUpdate() -> Effect<Action> {
        .run { send in
            await send(.effect(.checkAppUpdateResponse(checkAppUpdateUseCase.execute())))
        }
    }

    /// 앱이 살아 있는 동안 세션 완료에 생긴 일을 받는다. 뷰의 `.task`가 끝나면 함께 끝난다.
    private func observeFocusCompletionReports() -> Effect<Action> {
        .run { send in
            for await report in observeFocusCompletionReportsUseCase.execute() {
                await send(.effect(.focusCompletionReported(report)))
            }
        }
    }

    /// 앱이 살아 있는 동안 세션 만료를 받는다. 뷰의 `.task`가 끝나면 함께 끝난다.
    private func observeSessionExpired() -> Effect<Action> {
        .run { send in
            for await _ in observeSessionExpiredUseCase.execute() {
                await send(.effect(.sessionExpired))
            }
        }
    }

    /// 앱이 살아 있는 동안 네트워크 재연결을 받는다. 뷰의 `.task`가 끝나면 함께 끝난다.
    private func observeNetworkReconnected() -> Effect<Action> {
        .run { send in
            for await _ in observeNetworkReconnectedUseCase.execute() {
                await send(.effect(.networkReconnected))
            }
        }
    }

    /// 실패했던 로그인 확인을 한 번 다시 한다.
    private func retryPendingSignIn(_ state: inout State) -> Effect<Action> {
        guard state.needsSignInRetry else { return .none }
        state.needsSignInRetry = false
        return ensureSignedIn()
    }

    private func fetchProfile() -> Effect<Action> {
        .run { send in
            await send(.effect(.fetchProfileResponse(fetchProfileUseCase.execute())))
        }
    }
}

extension RootFeature.LogPath.State: Equatable {}
extension RootFeature.Focus.State: Equatable {}

private extension RootFeature.State {
    /// 스플래시 연출이 끝난 뒤에 띄운다. 연출 도중에 알림이 덮지 않게 한다.
    mutating func presentUpdateAlertIfNeeded() {
        guard isSplashFinished, !isUpdateChecked, alert == nil, let pendingUpdate else { return }
        alert = pendingUpdate.policy == .required ? .requiredUpdate : .optionalUpdate
    }

    /// 로그아웃하면 계정을 비우고 기록 스택을 닫은 뒤 타이머 탭으로 돌아간다.
    mutating func resetForLogout() {
        $profile.withLock { $0 = nil }
        // 이전 계정의 기록이 남아 보이지 않게 비운다.
        log = SessionLogHomeFeature.State()
        logPath.removeAll()
        // 다음 계정에게는 그 계정의 설문을 다시 찾는다.
        survey = SurveyFeature.State()
        selectedTab = .timer
    }
}
