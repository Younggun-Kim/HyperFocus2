import Dependencies
import DependenciesMacros

@DependencyClient
public struct ReviewPromptRepository: Sendable {
    /// 기기에 남긴 기록. 남긴 적이 없으면 빈 기록을 돌려준다.
    public var fetchReviewPromptHistory: @Sendable () async -> Result<ReviewPromptHistory, DomainError> = {
        .failure(.unknown)
    }
    public var updateReviewPromptHistory:
        @Sendable (_ history: ReviewPromptHistory) async -> Result<Void, DomainError> = { _ in .failure(.unknown) }
}

extension DependencyValues {
    public var reviewPromptRepository: ReviewPromptRepository {
        get { self[ReviewPromptRepository.self] }
        set { self[ReviewPromptRepository.self] = newValue }
    }
}

extension ReviewPromptRepository: TestDependencyKey {
    public static let testValue = Self()
}
