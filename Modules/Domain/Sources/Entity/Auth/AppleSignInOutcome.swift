/// Apple 계정으로 로그인한 결과.
public enum AppleSignInOutcome: Sendable, Equatable {
    /// 쓰던 익명 계정에 Apple 계정을 연동했다. 익명으로 쌓은 기록이 그대로 이어진다.
    case linked
    /// 이미 연동돼 있던 Apple 계정으로 로그인했다.
    case signedIn
}
