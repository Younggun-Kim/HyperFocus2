/// 고를 수 있는 집중 시간 하나.
public struct FocusDuration: Sendable, Equatable, Identifiable {
    /// 서버가 표시용으로 만든 문구(예: `25min`). 없으면 화면이 `seconds`로 만든다.
    public var label: String?
    public var seconds: Int

    public var id: Int { seconds }

    public init(seconds: Int, label: String? = nil) {
        self.seconds = seconds
        self.label = label
    }
}

extension FocusDuration {
    /// 서버 추천을 받지 못했을 때 쓰는 시간. 시간을 고를 수 없으면 세션을 시작할 수 없다.
    public static let defaults: [FocusDuration] = [300, 900, 1500, 3600].map { FocusDuration(seconds: $0) }
}
