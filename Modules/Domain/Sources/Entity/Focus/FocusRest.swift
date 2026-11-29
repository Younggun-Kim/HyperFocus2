/// 집중 세션을 끝낸 뒤 쉬는 시간.
public struct FocusRest: Sendable, Equatable, Identifiable {
    public var id: String
    /// 쉬기로 한 시간(초). 연장하면 늘어난다.
    public var targetDurationSeconds: Int
    /// 서버가 마지막으로 받은 쉰 시간(초)
    public var actualDurationSeconds: Int
    /// 더 연장할 수 있는지. 횟수는 서버가 정한다.
    public var canExtend: Bool

    public init(id: String, targetDurationSeconds: Int, actualDurationSeconds: Int = 0, canExtend: Bool) {
        self.id = id
        self.targetDurationSeconds = targetDurationSeconds
        self.actualDurationSeconds = actualDurationSeconds
        self.canExtend = canExtend
    }
}

extension FocusRest {
    /// 한 번 쉬는 시간(초)
    public static let defaultDurationSeconds = 5 * 60
}

/// 휴식을 연장한 결과.
public struct FocusRestExtension: Sendable, Equatable {
    /// 연장한 뒤의 쉬기로 한 시간(초)
    public var targetDurationSeconds: Int
    public var canExtend: Bool

    public init(targetDurationSeconds: Int, canExtend: Bool) {
        self.targetDurationSeconds = targetDurationSeconds
        self.canExtend = canExtend
    }
}
