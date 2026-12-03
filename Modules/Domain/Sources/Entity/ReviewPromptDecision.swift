/// 지금 앱 리뷰를 물을지 정한 결과.
public struct ReviewPromptDecision: Sendable, Equatable {
    public enum Verdict: Sendable, Equatable {
        /// 묻는다.
        case prompt
        /// 기록에 남긴 세션이 아직 모자라다.
        case notEnoughSessions
        /// 방금 끝낸 세션이 산만했다고 답했다.
        case distracted
        /// 이 버전에서 이미 물었다.
        case alreadyPromptedThisVersion
        /// 물을 차례지만 이 기기의 사용은 내부 트래픽이다.
        case internalTraffic
    }

    public var verdict: Verdict
    /// 방금 끝낸 세션까지 센, 기록에 남긴 세션 수
    public var completedSessionCount: Int

    public var shouldPrompt: Bool { verdict == .prompt }

    public init(verdict: Verdict, completedSessionCount: Int) {
        self.verdict = verdict
        self.completedSessionCount = completedSessionCount
    }
}
