/// 집중 세션을 기록에 남기며 끝낼 때 보내는 값.
public struct FocusSessionCompletion: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// 타이머가 목표 시간을 다 채웠다.
        case timerFinished
        /// 사용자가 목표 시간 전에 저장하고 끝냈다.
        case savedEarly
    }

    public var actualDurationSeconds: Int
    public var kind: Kind
    /// 고르지 않았으면 없다.
    public var satisfaction: FocusSatisfaction?

    public init(actualDurationSeconds: Int, kind: Kind, satisfaction: FocusSatisfaction? = nil) {
        self.actualDurationSeconds = actualDurationSeconds
        self.kind = kind
        self.satisfaction = satisfaction
    }
}
