import Dependencies
import DependenciesMacros

/// 지금 사용자에게 띄울 설문을 찾는다.
@DependencyClient
public struct FetchSurveyPromptUseCase: Sendable {
    public var execute: @Sendable () async -> Result<SurveyPrompt, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var fetchSurveyPromptUseCase: FetchSurveyPromptUseCase {
        get { self[FetchSurveyPromptUseCase.self] }
        set { self[FetchSurveyPromptUseCase.self] = newValue }
    }
}

extension FetchSurveyPromptUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.surveyRepository) var surveyRepository
            return await surveyRepository.fetchSurveyPrompt().map { prompt in
                // 이어서 물을 것이 없는 답이면 띄우지 않는다.
                if case let .pmfFollowUp(answer) = prompt, answer.followUpTopic == nil {
                    return .none
                }
                return prompt
            }
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
