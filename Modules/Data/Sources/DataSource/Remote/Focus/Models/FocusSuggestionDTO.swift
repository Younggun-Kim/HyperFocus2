import Domain

struct GoalSuggestionsResponseDTO: Decodable, Sendable, Equatable {
    /// 서버 값: `PERSONALIZED`(지난 기록에서 뽑음) | `DEFAULT`
    var type: String?
    /// 지난 기록이 있는지. 이 필드를 주지 않는 서버도 있다.
    var hasHistory: Bool?
    let suggestions: [GoalSuggestionDTO]
}

struct GoalSuggestionDTO: Decodable, Sendable, Equatable {
    let name: String
    let durationSeconds: Int
}

struct DurationSuggestionDTO: Decodable, Sendable, Equatable {
    let label: String
    let durationSeconds: Int
}

extension GoalSuggestionsResponseDTO {
    func toEntity() -> FocusGoalSuggestions {
        FocusGoalSuggestions(
            goals: suggestions.map { FocusGoalSuggestion(goal: $0.name, durationSeconds: $0.durationSeconds) },
            history: hasHistory.map(FocusHistory.reported) ?? .inferred(type == "PERSONALIZED")
        )
    }
}

extension DurationSuggestionDTO {
    func toEntity() -> FocusDuration {
        FocusDuration(seconds: durationSeconds, label: label)
    }
}
