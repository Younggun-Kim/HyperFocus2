import ActivityKit
import Foundation

/// 집중 세션의 Live Activity. 앱이 시작하고 위젯 확장이 그린다.
public struct FocusActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        /// 타이머가 0이 되는 시각. 멈춰 있을 때는 쓰지 않는다.
        public var endDate: Date
        /// 멈춰 있을 때 보여 주는 남은 시간(초)
        public var remainingSeconds: Int
        public var isPaused: Bool

        public init(endDate: Date, remainingSeconds: Int, isPaused: Bool) {
            self.endDate = endDate
            self.remainingSeconds = remainingSeconds
            self.isPaused = isPaused
        }
    }

    public var session: FocusWidgetSession

    public init(session: FocusWidgetSession) {
        self.session = session
    }
}
