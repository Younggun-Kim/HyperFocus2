/// 집중 홈에서 고를 수 있는 목표와 시간.
///
/// 계정마다 하나뿐인 값이라 `Identifiable`을 채택하지 않는다.
public struct FocusSuggestions: Sendable, Equatable {
    /// 기록이 없는 사용자는 비어 있다. 앱이 목표를 대신 정해 주지 않는다.
    public var goals: [FocusGoalSuggestion]
    /// 비어 있지 않다. 받지 못하면 `FocusDuration.defaults`를 쓴다.
    public var durations: [FocusDuration]
    /// 지난 기록이 있는지. 목표 추천을 받지 못했으면 알 수 없어 nil이다.
    public var history: FocusHistory?
    /// 시간 추천을 받지 못한 이유. 있으면 `durations`는 기본 시간이다.
    public var durationFailure: DomainError?

    public init(
        goals: [FocusGoalSuggestion],
        durations: [FocusDuration],
        history: FocusHistory? = nil,
        durationFailure: DomainError? = nil
    ) {
        self.goals = goals
        self.durations = durations
        self.history = history
        self.durationFailure = durationFailure
    }
}
