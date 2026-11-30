import Foundation

/// 집중 세션. 서버에 닿지 못하고 시작한 세션은 기기에만 있다(`isLocal`).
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

extension FocusSession {
    private static let localIDPrefix = "local-"

    /// 서버에 닿지 못해 기기에서만 만든 세션인가. 서버에 없으므로 서버에 알리지 않고 기록에도 남지 않는다.
    public var isLocal: Bool { Self.isLocal(id: id) }

    public static func isLocal(id: ID) -> Bool { id.hasPrefix(localIDPrefix) }

    /// 서버 없이 타이머를 돌리기 위한 세션. `uuid`는 세션마다 달라야 한다.
    public static func local(_ request: FocusSessionStart, uuid: UUID, startedAt: Date) -> FocusSession {
        FocusSession(
            id: localIDPrefix + uuid.uuidString,
            goal: request.goal,
            targetDurationSeconds: request.targetDurationSeconds,
            startedAt: startedAt
        )
    }
}
