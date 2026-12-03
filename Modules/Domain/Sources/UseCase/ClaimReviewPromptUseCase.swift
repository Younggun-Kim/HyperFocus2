import Dependencies
import DependenciesMacros

/// 집중 세션을 기록에 남길 때마다 부른다. 지금 앱 리뷰를 물어도 되는지, 묻지 않는다면 왜인지 답한다.
@DependencyClient
public struct ClaimReviewPromptUseCase: Sendable {
    /// 묻기로 하면(`shouldPrompt`) 이 버전에서 물은 것으로 남는다. 부른 쪽이 바로 물어야 한다.
    /// - Parameter satisfaction: 방금 끝낸 세션에 고른 만족도. 고르지 않았으면 nil이다.
    public var execute:
        @Sendable (
            _ satisfaction: FocusSatisfaction?,
            _ appVersion: String
        ) async -> Result<ReviewPromptDecision, DomainError> = { _, _ in .failure(.unknown) }
}

extension ClaimReviewPromptUseCase {
    /// 기록에 남긴 세션이 이만큼 되면 묻는다. 끝까지 한 사용자가 드물어 첫 번째에 묻는다.
    public static let requiredCompletedSessionCount = 1
}

extension DependencyValues {
    public var claimReviewPromptUseCase: ClaimReviewPromptUseCase {
        get { self[ClaimReviewPromptUseCase.self] }
        set { self[ClaimReviewPromptUseCase.self] = newValue }
    }
}

extension ClaimReviewPromptUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { satisfaction, appVersion in
            @Dependency(\.reviewPromptRepository) var repository
            @Dependency(\.internalTrafficRepository) var internalTrafficRepository

            var history: ReviewPromptHistory
            switch await repository.fetchReviewPromptHistory() {
            case let .success(value): history = value
            case let .failure(error): return .failure(error)
            }

            // 세션은 만족도와 상관없이 센다. 묻지 않을 뿐이다.
            history.completedSessionCount += 1
            // 시스템은 1년에 세 번만 띄워 준다. 좋지 않았던 직후와, 이미 물은 버전에서는 아낀다.
            let verdict: ReviewPromptDecision.Verdict =
                if history.completedSessionCount < requiredCompletedSessionCount {
                    .notEnoughSessions
                } else if satisfaction == .distracted {
                    .distracted
                } else if history.lastPromptedVersion == appVersion {
                    .alreadyPromptedThisVersion
                } else if internalTrafficRepository.isInternalTraffic() {
                    .internalTraffic
                } else {
                    .prompt
                }
            if verdict == .prompt {
                history.lastPromptedVersion = appVersion
            }
            let decision = ReviewPromptDecision(verdict: verdict, completedSessionCount: history.completedSessionCount)
            return await repository.updateReviewPromptHistory(history).map { decision }
        }
    )
    public static let testValue = Self()
}
