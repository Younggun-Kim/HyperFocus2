import Foundation

/// 위젯, Live Activity, 홈 화면 Quick Action이 앱을 여는 주소.
public enum FocusDeepLink: Equatable, Sendable {
    /// 마지막으로 쓴 목표와 시간으로 세션을 바로 시작한다.
    case start
    /// 진행 중인 세션을 보여 준다. 앱을 열기만 하면 된다.
    case detail

    public static let scheme = "hyperfocus"
    /// 홈 화면 Quick Action "Start Focus"의 type
    public static let startShortcutType = "com.hyperfocus.quickaction.startfocus"

    public init?(url: URL) {
        guard url.scheme == Self.scheme, url.host == "focus" else { return nil }
        switch url.path {
        case "/start": self = .start
        case "/detail": self = .detail
        default: return nil
        }
    }

    public var url: URL {
        switch self {
        case .start: URL(string: "\(Self.scheme)://focus/start")!
        case .detail: URL(string: "\(Self.scheme)://focus/detail")!
        }
    }
}
