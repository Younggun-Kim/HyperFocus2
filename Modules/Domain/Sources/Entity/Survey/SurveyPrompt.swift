/// 지금 사용자에게 띄울 설문.
public enum SurveyPrompt: Sendable, Equatable {
    /// 띄울 것이 없다.
    case none
    /// 답을 고르고 이어지는 질문까지 받는 설문
    case pmf
    /// 답은 이미 골랐고 이어지는 질문만 남았다.
    case pmfFollowUp(PmfAnswer)
}
