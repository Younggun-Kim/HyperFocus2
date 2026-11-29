/// 사용자가 세션을 그만두며 고른 이유.
public enum FocusAbandonReason: Sendable, Equatable, CaseIterable {
    /// 딴생각이 났다.
    case mindWandered
    /// 밖에서 방해를 받았다.
    case interrupted
    /// 이유 없이 지운다.
    case discarded
}
