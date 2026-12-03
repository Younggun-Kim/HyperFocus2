import Dependencies
import Domain

public enum DataModule {
    /// 원본 앱이 남긴 토큰, 보내지 못한 세션 완료, 고른 배경음, 리뷰 요청 기록을 이 앱의 저장소로 옮긴다.
    public static func migrateLegacyStorage() {
        LegacyStorageMigration(
            tokenStorage: KeychainTokenStorage(),
            completionStore: PendingCompletionStore(),
            soundSelectionStore: SoundSelectionStore(),
            reviewPromptStore: ReviewPromptStore()
        ).run()
    }

    /// 앱 진입점(`HyperFocusApp.init`)에서 Store를 만들기 전에 한 번 호출한다.
    ///
    /// swift-dependencies는 `liveValue`를 런타임 conformance 조회로 찾기 때문에,
    /// 코드에서 직접 참조하지 않으면 링커가 Data의 구현 파일을 바이너리에 넣지 않는다.
    /// 여기서 각 Repository의 `liveValue`를 하나씩 명시해 링크와 등록을 함께 보장한다.
    /// 빈 함수로는 안 된다. 새 Repository를 추가하면 반드시 이 목록에도 추가한다.
    /// - Parameter isInternalBuild: 실사용자가 아닌 빌드(개발 빌드, 시뮬레이터, TestFlight)다.
    public static func bootstrap(isInternalBuild: Bool) {
        prepareDependencies {
            $0.sampleRepository = SampleRepository.liveValue
            $0.settingRepository = SettingRepository.liveValue
            $0.feedbackRepository = FeedbackRepository.liveValue
            $0.authRepository = AuthRepository.liveValue
            $0.appVersionRepository = AppVersionRepository.liveValue
            $0.sessionLogRepository = SessionLogRepository.liveValue
            $0.focusSuggestionRepository = FocusSuggestionRepository.liveValue
            $0.focusSessionRepository = FocusSessionRepository.liveValue
            $0.focusSoundRepository = FocusSoundRepository.liveValue
            $0.focusRestRepository = FocusRestRepository.liveValue
            $0.reviewPromptRepository = ReviewPromptRepository.liveValue
            $0.surveyRepository = SurveyRepository.liveValue
            $0.pushTokenRepository = PushTokenRepository.liveValue
            $0.networkStatusRepository = NetworkStatusRepository.liveValue
            $0.internalTrafficRepository = .live(store: InternalTesterStore(), isInternalBuild: isInternalBuild)
        }
    }
}
