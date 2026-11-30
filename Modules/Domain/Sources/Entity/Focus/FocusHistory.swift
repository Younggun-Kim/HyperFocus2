/// 사용자에게 지난 집중 기록이 있는지.
public enum FocusHistory: Sendable, Equatable {
    /// 서버가 알려 준 값
    case reported(Bool)
    /// 서버가 알려 주지 않아 추천의 종류로 미뤄 본 값. 목표 없이 끝낸 세션만 있는 사용자는 없다고 나온다.
    case inferred(Bool)

    public var hasHistory: Bool {
        switch self {
        case let .reported(value), let .inferred(value): value
        }
    }
}

/// 서버가 준 목표 추천과, 함께 알려 준 기록 보유 여부.
public struct FocusGoalSuggestions: Sendable, Equatable {
    public var goals: [FocusGoalSuggestion]
    public var history: FocusHistory

    public init(goals: [FocusGoalSuggestion], history: FocusHistory) {
        self.goals = goals
        self.history = history
    }
}
