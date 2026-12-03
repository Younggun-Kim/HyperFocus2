/// 세션을 끝낸 기록이 어디까지 갔는지.
public enum FocusCompletionOutcome: Sendable, Equatable {
    /// 서버 기록에 남았다. 서버가 완료로 인정하지 않았으면(너무 짧음) `accepted`가 false다.
    case recorded(accepted: Bool)
    /// 서버에 닿지 못해 기기에 남겼다. 다음 동기화에서 보낸다.
    case savedOnDevice
}
