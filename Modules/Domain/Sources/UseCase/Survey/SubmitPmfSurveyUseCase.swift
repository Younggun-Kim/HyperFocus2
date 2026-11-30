import Dependencies
import DependenciesMacros
import Foundation

/// 고른 답과 이어지는 질문에 적은 답을 보낸다. 적은 답은 비어 있어도 된다.
@DependencyClient
public struct SubmitPmfSurveyUseCase: Sendable {
    public var execute: @Sendable (_ answer: PmfAnswer, _ comment: String) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var submitPmfSurveyUseCase: SubmitPmfSurveyUseCase {
        get { self[SubmitPmfSurveyUseCase.self] }
        set { self[SubmitPmfSurveyUseCase.self] = newValue }
    }
}

extension SubmitPmfSurveyUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { answer, comment in
            @Dependency(\.surveyRepository) var surveyRepository
            let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
            // 이어서 묻지 않는 답이면 적은 글이 있어도 보내지 않는다.
            let hasComment = answer.followUpTopic != nil && !trimmed.isEmpty
            return await surveyRepository.submitPmfSurvey(answer, hasComment ? trimmed : nil)
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
