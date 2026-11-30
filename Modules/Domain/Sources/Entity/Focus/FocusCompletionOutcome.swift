/// 세션을 끝낸 기록이 어디까지 갔는지.
public enum FocusCompletionOutcome: Sendable, Equatable {
    /// 서버 기록에 남았다.
    case recorded
    /// 서버에 닿지 못해 기기에 남겼다. 다음 동기화에서 보낸다.
    case savedOnDevice
    /// 기기에서만 만든 세션이라 기록하지 않았다.
    case notRecorded
}
