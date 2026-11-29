/// 집중 홈에서 고를 수 있는 목표와 시간.
///
/// 계정마다 하나뿐인 값이라 `Identifiable`을 채택하지 않는다.
public struct FocusSuggestions: Sendable, Equatable {
    /// 기록이 없는 사용자는 비어 있다. 앱이 목표를 대신 정해 주지 않는다.
    public var goals: [FocusGoalSuggestion]
    /// 비어 있지 않다. 받지 못하면 `FocusDuration.defaults`를 쓴다.
    public var durations: [FocusDuration]

    public init(goals: [FocusGoalSuggestion], durations: [FocusDuration]) {
        self.goals = goals
        self.durations = durations
    }
}
