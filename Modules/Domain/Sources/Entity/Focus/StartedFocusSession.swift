/// 집중 세션을 시작한 결과.
public struct StartedFocusSession: Sendable, Equatable {
    /// 시작한 세션. 서버에 남아 있던 세션을 이어받았으면 그 세션이다.
    public var session: FocusSession
    /// 새 세션을 막고 있어 앱이 정리한 세션. 정리하지 않았으면 nil이다.
    public var cleanedUpSession: FocusSession?

    public init(session: FocusSession, cleanedUpSession: FocusSession? = nil) {
        self.session = session
        self.cleanedUpSession = cleanedUpSession
    }
}
