import Domain

/// 설문 화면의 문구.
enum PmfSurveyText {
    static let title = "One question, if you have a second"
    static let question = "How would you feel if you could no longer use HyperFocus?"
    static let submit = "Send"
    static let notNow = "Not now"
    static let followUpTitle = "You answered — thank you"
    static let followUpHint = "One line is plenty."
    static let commentPlaceholder = "Type here"
    static let skip = "Skip"
}

extension PmfAnswer {
    var title: String {
        switch self {
        case .veryDisappointed: return "Very disappointed"
        case .somewhatDisappointed: return "Somewhat disappointed"
        case .notDisappointed: return "Not disappointed"
        }
    }
}

extension PmfFollowUpTopic {
    var question: String {
        switch self {
        case .mainBenefit: return "What's the main thing it does for you?"
        case .improvement: return "What would make it better?"
        }
    }

    /// 눌러서 답할 수 있는 보기. 빈칸만 주면 아무도 적지 않아서 먼저 보여 준다.
    /// 고른 문장을 그대로 보내므로, 문구를 바꾸면 모아 둔 답과 따로 세어진다.
    var choices: [String] {
        switch self {
        case .mainBenefit:
            return [
                "Starting is easier",
                "I don't feel guilty when I stop",
                "It keeps me on task",
                "The sounds help me focus",
            ]
        case .improvement:
            return [
                "I forget it exists",
                "I want more sounds",
                "I want to see my progress",
                "It doesn't fit how I work",
                "Something felt broken",
            ]
        }
    }
}
