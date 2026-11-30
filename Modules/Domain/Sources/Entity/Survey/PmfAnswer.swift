/// "이 앱을 더 쓸 수 없다면 어떤 기분일까요?"에 고른 답.
/// API에 보내는 문자열은 저장 방식에 묶인 값이라 Data가 매핑한다.
public enum PmfAnswer: CaseIterable, Sendable, Equatable {
    case veryDisappointed
    case somewhatDisappointed
    case notDisappointed
}

/// 답을 고른 사람에게 이어서 묻는 것.
public enum PmfFollowUpTopic: Sendable, Equatable {
    /// 앱이 해 주는 가장 큰 일
    case mainBenefit
    /// 나아졌으면 하는 점
    case improvement
}

extension PmfAnswer {
    /// 이 답에 이어서 묻는 것. 실망하지 않는다고 답한 사람에게는 묻지 않는다.
    public var followUpTopic: PmfFollowUpTopic? {
        switch self {
        case .veryDisappointed: return .mainBenefit
        case .somewhatDisappointed: return .improvement
        case .notDisappointed: return nil
        }
    }
}
