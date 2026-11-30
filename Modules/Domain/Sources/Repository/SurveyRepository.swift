import Dependencies
import DependenciesMacros

/// 설문 포트. 구현(`liveValue`)은 Data 모듈에 둔다.
/// Feature는 이 타입을 직접 쓰지 않고 UseCase를 통해서만 접근한다.
@DependencyClient
public struct SurveyRepository: Sendable {
    public var fetchSurveyPrompt: @Sendable () async -> Result<SurveyPrompt, DomainError> = { .failure(.unknown) }
    /// - Parameter comment: 이어지는 질문에 적은 답. 적지 않았으면 nil
    public var submitPmfSurvey: @Sendable (_ answer: PmfAnswer, _ comment: String?) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
    public var submitPmfFollowUp: @Sendable (_ topic: PmfFollowUpTopic, _ comment: String) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
    /// 이어지는 질문에 답하지 않기로 했다고 남긴다.
    public var skipPmfFollowUp: @Sendable () async -> Result<Void, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var surveyRepository: SurveyRepository {
        get { self[SurveyRepository.self] }
        set { self[SurveyRepository.self] = newValue }
    }
}

extension SurveyRepository: TestDependencyKey {
    public static let testValue = Self()
    public static let previewValue = Self(
        fetchSurveyPrompt: { .success(.none) },
        submitPmfSurvey: { _, _ in .success(()) },
        submitPmfFollowUp: { _, _ in .success(()) },
        skipPmfFollowUp: { .success(()) }
    )
}
