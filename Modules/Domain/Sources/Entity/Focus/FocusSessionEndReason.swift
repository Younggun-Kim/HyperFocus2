/// 세션을 끝낸 주체. 서버가 이탈을 집계할 때 둘을 구분한다.
public enum FocusSessionEndReason: Sendable, Equatable {
    /// 사용자가 직접 그만뒀다.
    case userAbandoned(FocusAbandonReason)
    /// 끝을 보고하지 못하고 남은 세션을 앱이 정리했다. 사용자의 포기가 아니다.
    case staleCleanup
}
