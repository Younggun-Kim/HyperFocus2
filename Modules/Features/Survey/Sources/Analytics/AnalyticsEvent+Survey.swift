import Analytics
import Domain

/// 이어지는 질문의 답을 어떻게 채웠는지
public enum PmfCommentSource: String, Sendable {
    /// 보기를 눌렀다.
    case choice = "chip"
    case typed
    /// 적지 않았다.
    case none
}

extension AnalyticsEvent {
    /// 적은 글은 보내지 않는다. 적었는지와 어떻게 채웠는지만 남긴다.
    static func submitPmfSurvey(_ answer: PmfAnswer, source: PmfCommentSource) -> Self {
        let answerValue: AnalyticsValue =
            switch answer {
            case .veryDisappointed: "VERY_DISAPPOINTED"
            case .somewhatDisappointed: "SOMEWHAT_DISAPPOINTED"
            case .notDisappointed: "NOT_DISAPPOINTED"
            }
        return Self(
            "submit_pmf_survey",
            properties: [
                "answer": answerValue,
                "has_written_answer": .bool(source != .none),
                "answer_source": .string(source.rawValue),
            ]
        )
    }
}
