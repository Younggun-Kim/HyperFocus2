/// 집중한 시간이 정해 둔 분에 닿았을 때 보여 주는 응원.
public struct FocusMilestone: Sendable, Equatable, Identifiable {
    public var id: String
    /// 몇 분에 닿았는지
    public var minute: Int
    public var message: String

    public init(id: String, minute: Int, message: String) {
        self.id = id
        self.minute = minute
        self.message = message
    }
}

extension FocusMilestone {
    /// 응원을 보여 주는 분. 일찍 떠나는 사용자도 한 번은 보도록 1분과 3분을 둔다.
    public static let minutes = [1, 3, 5, 15, 25, 40, 60]

    /// `elapsedSeconds`만큼 집중했을 때 닿아 있는 분. 정해 둔 분이 아니면 nil이다.
    public static func minute(reachedAt elapsedSeconds: Int) -> Int? {
        let minute = elapsedSeconds / 60
        return minutes.contains(minute) ? minute : nil
    }
}
