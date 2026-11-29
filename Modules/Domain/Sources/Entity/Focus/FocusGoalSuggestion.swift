/// 사용자의 지난 기록에서 뽑은 목표 추천. 목표와 그때 쓴 시간을 함께 준다.
public struct FocusGoalSuggestion: Sendable, Equatable, Identifiable {
    public var goal: String
    public var durationSeconds: Int

    public var id: String { goal }

    public init(goal: String, durationSeconds: Int) {
        self.goal = goal
        self.durationSeconds = durationSeconds
    }
}
