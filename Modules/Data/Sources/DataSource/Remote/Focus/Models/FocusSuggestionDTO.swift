import Domain

/// 화면이 쓰는 필드만 받는다. 서버는 추천 종류(`type`)와 기록 보유 여부도 함께 보낸다.
struct GoalSuggestionsResponseDTO: Decodable, Sendable, Equatable {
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
    func toEntity() -> [FocusGoalSuggestion] {
        suggestions.map { FocusGoalSuggestion(goal: $0.name, durationSeconds: $0.durationSeconds) }
    }
}

extension DurationSuggestionDTO {
    func toEntity() -> FocusDuration {
        FocusDuration(seconds: durationSeconds, label: label)
    }
}
