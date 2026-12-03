import Dependencies
import DependenciesMacros
import Foundation

/// 답을 이미 고른 사람이 이어지는 질문에 적은 답을 보낸다.
@DependencyClient
public struct SubmitPmfFollowUpUseCase: Sendable {
    public var execute: @Sendable (_ answer: PmfAnswer, _ comment: String) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var submitPmfFollowUpUseCase: SubmitPmfFollowUpUseCase {
        get { self[SubmitPmfFollowUpUseCase.self] }
        set { self[SubmitPmfFollowUpUseCase.self] = newValue }
    }
}

extension SubmitPmfFollowUpUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { answer, comment in
            @Dependency(\.surveyRepository) var surveyRepository
            let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
            // 빈 답은 답이 아니다. 답하지 않기로 한 것은 `SkipPmfFollowUpUseCase`로 남긴다.
            guard let topic = answer.followUpTopic, !trimmed.isEmpty else {
                return .failure(.invalid(statusCode: nil))
            }
            return await surveyRepository.submitPmfFollowUp(topic, trimmed)
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
