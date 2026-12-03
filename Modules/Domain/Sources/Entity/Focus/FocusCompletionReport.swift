/// 세션 완료 한 건이 서버 기록에 남기까지 생긴 일.
///
/// 화면이 받는 결과(`FocusCompletionOutcome`)에는 없는 것을 담는다. 서버가 완료로 인정했는지, 왜 보내지 못했는지,
/// 나중에 보낸 것이 어떻게 됐는지는 화면이 떠난 뒤에 정해지기도 한다.
public struct FocusCompletionReport: Sendable, Equatable {
    public enum Event: Sendable, Equatable {
        /// 바로 서버에 남았다. 너무 짧은 세션은 서버가 완료로 인정하지 않는다(`accepted`가 false).
        case recorded(accepted: Bool)
        /// 서버에 닿지 못해 기기에 남겼다. `pendingCount`는 그때 기기에 남아 있는 완료의 수다.
        case deferred(reason: DomainError, pendingCount: Int)
        /// 기기에 남겼던 것을 나중에 보냈다. `delaySeconds`는 기기에 머문 시간이다.
        case synced(accepted: Bool, delaySeconds: Int)
        /// 기기에 남겼던 것을 보내지 못하고 버렸다.
        case dropped(DropReason)
    }

    public enum DropReason: Sendable, Equatable {
        /// 너무 오래 남아 있었다.
        case expired
        /// 서버가 거절했다(없는 세션, 이미 끝난 세션).
        case rejected
        /// 기기에서 만든 세션인데 서버에 만들 값이 없다.
        case missingStart
    }

    public var sessionID: FocusSession.ID
    public var actualDurationSeconds: Int
    /// 모르면 nil이다. 이 값을 남기기 전에 기기에 남긴 완료에는 없다.
    public var targetDurationSeconds: Int?
    public var kind: FocusSessionCompletion.Kind
    public var event: Event

    public init(
        sessionID: FocusSession.ID,
        actualDurationSeconds: Int,
        targetDurationSeconds: Int?,
        kind: FocusSessionCompletion.Kind,
        event: Event
    ) {
        self.sessionID = sessionID
        self.actualDurationSeconds = actualDurationSeconds
        self.targetDurationSeconds = targetDurationSeconds
        self.kind = kind
        self.event = event
    }
}
