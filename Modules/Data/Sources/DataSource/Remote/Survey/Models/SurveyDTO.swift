import Domain

struct PmfEligibilityResponseDTO: Decodable, Sendable, Equatable {
    let eligible: Bool
    /// 답은 골랐지만 이어지는 질문에는 아직 답하지 않았다. 이때 `eligible`은 false다.
    let followUpPending: Bool?
    /// 이미 고른 답. 서버 값은 `PmfAnswer.apiValue`와 같다.
    let answeredDisappointment: String?
}

extension PmfEligibilityResponseDTO {
    /// 모르는 답이 오면 띄우지 않는다. 엉뚱한 질문을 띄우는 것보다 낫다.
    func toEntity() -> SurveyPrompt {
        if eligible { return .pmf }
        guard followUpPending == true,
              let answer = PmfAnswer.allCases.first(where: { $0.apiValue == answeredDisappointment })
        else { return .none }
        return .pmfFollowUp(answer)
    }
}

/// 이어지는 질문의 답은 질문에 맞는 칸 하나에만 넣는다. 비어 있는 칸은 보내지 않는다.
struct PmfSurveyRequestDTO: Encodable, Sendable, Equatable {
    let disappointment: String
    let mainBenefit: String?
    let improvement: String?
    let appVersion: String?
}

struct PmfFollowUpRequestDTO: Encodable, Sendable, Equatable {
    let mainBenefit: String?
    let improvement: String?

    init(topic: PmfFollowUpTopic, comment: String) {
        mainBenefit = topic == .mainBenefit ? comment : nil
        improvement = topic == .improvement ? comment : nil
    }
}

extension PmfAnswer {
    /// API와 주고받는 문자열. 저장 방식에 묶인 값이라 Domain이 아니라 여기 둔다.
    var apiValue: String {
        switch self {
        case .veryDisappointed: return "VERY_DISAPPOINTED"
        case .somewhatDisappointed: return "SOMEWHAT_DISAPPOINTED"
        case .notDisappointed: return "NOT_DISAPPOINTED"
        }
    }
}
