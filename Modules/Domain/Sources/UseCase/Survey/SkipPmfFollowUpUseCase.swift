import Dependencies
import DependenciesMacros

/// 이어지는 질문에 답하지 않기로 했다고 남긴다. 남겨야 같은 질문을 다시 받지 않는다.
@DependencyClient
public struct SkipPmfFollowUpUseCase: Sendable {
    public var execute: @Sendable () async -> Result<Void, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var skipPmfFollowUpUseCase: SkipPmfFollowUpUseCase {
        get { self[SkipPmfFollowUpUseCase.self] }
        set { self[SkipPmfFollowUpUseCase.self] = newValue }
    }
}

extension SkipPmfFollowUpUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.surveyRepository) var surveyRepository
            return await surveyRepository.skipPmfFollowUp()
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
