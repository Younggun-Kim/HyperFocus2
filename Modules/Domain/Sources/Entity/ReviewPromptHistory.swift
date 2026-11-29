/// 앱 리뷰를 물을지 정하는 데 쓰는 기록. 기기마다 하나다.
public struct ReviewPromptHistory: Sendable, Equatable {
    /// 기록에 남긴 집중 세션 수
    public var completedSessionCount: Int
    /// 마지막으로 리뷰를 물은 앱 버전. 물은 적이 없으면 nil이다.
    public var lastPromptedVersion: String?

    public init(completedSessionCount: Int = 0, lastPromptedVersion: String? = nil) {
        self.completedSessionCount = completedSessionCount
        self.lastPromptedVersion = lastPromptedVersion
    }
}
