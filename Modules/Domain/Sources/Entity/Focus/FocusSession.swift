import Foundation

/// 서버에 만들어진 집중 세션.
public struct FocusSession: Sendable, Equatable, Identifiable {
    public var id: String
    /// 사용자가 적은 목표. 적지 않았으면 없다.
    public var goal: String?
    /// 목표 시간(초). 목표 시간이 없는 세션도 있다.
    public var targetDurationSeconds: Int?
    /// 서버가 마지막으로 받은 집중 시간(초)
    public var actualDurationSeconds: Int
    public var startedAt: Date

    public init(
        id: String,
        goal: String? = nil,
        targetDurationSeconds: Int? = nil,
        actualDurationSeconds: Int = 0,
        startedAt: Date
    ) {
        self.id = id
        self.goal = goal
        self.targetDurationSeconds = targetDurationSeconds
        self.actualDurationSeconds = actualDurationSeconds
        self.startedAt = startedAt
    }
}
