import Foundation

/// 집중 세션. 서버에 닿지 못하고 시작한 세션은 끝낼 때까지 기기에만 있다(`isLocal`).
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
    /// 목표 시간을 바꿀 때 집중한 시간 위로 남겨 두는 여유(초).
    /// 서버는 요청을 받은 시각의 집중 시간보다 짧은 목표를 거절한다.
    public static let targetChangeHeadroomSeconds = 30

    /// `elapsedSeconds`초 집중한 세션이 새로 고를 수 있는 가장 짧은 목표 시간(초)
    public static func minimumTargetSeconds(elapsedSeconds: Int) -> Int {
        elapsedSeconds + targetChangeHeadroomSeconds
    }
}

extension FocusSession {
    private static let localIDPrefix = "local-"

    /// 서버에 닿지 못해 기기에서 만든 세션인가. 도는 동안에는 서버에 없어 알리지 않고, 끝내면 서버에 만들어 기록에 남긴다.
    public var isLocal: Bool { Self.isLocal(id: id) }

    public static func isLocal(id: ID) -> Bool { id.hasPrefix(localIDPrefix) }

    /// 기기에서 만든 세션을 서버에 만들 때 함께 보내는 값. 여러 번 보내도 서버가 같은 세션으로 알아본다.
    /// 서버에서 받은 세션에는 없다.
    public var clientSessionID: String? {
        isLocal ? String(id.dropFirst(Self.localIDPrefix.count)) : nil
    }

    /// 서버 없이 타이머를 돌리기 위한 세션. `uuid`는 세션마다 달라야 한다(`clientSessionID`가 된다).
    public static func local(_ request: FocusSessionStart, uuid: UUID, startedAt: Date) -> FocusSession {
        FocusSession(
            id: localIDPrefix + uuid.uuidString,
            goal: request.goal,
            targetDurationSeconds: request.targetDurationSeconds,
            startedAt: startedAt
        )
    }
}
