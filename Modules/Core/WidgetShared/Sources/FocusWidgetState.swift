import Foundation

/// 위젯과 Live Activity에 보여 줄 집중 세션.
public struct FocusWidgetSession: Codable, Equatable, Sendable {
    public var id: String
    /// 사용자가 적은 목표. 적지 않았으면 없다.
    public var goal: String?
    /// 목표 시간(초)
    public var totalSeconds: Int

    public init(id: String, goal: String?, totalSeconds: Int) {
        self.id = id
        self.goal = goal
        self.totalSeconds = totalSeconds
    }
}

/// 위젯과 Live Activity가 그리는 상태. 앱이 바뀔 때마다 남긴다.
public enum FocusWidgetState: Codable, Equatable, Sendable {
    /// 진행 중인 세션이 없다.
    case ready
    /// 타이머가 돌고 있다. 남은 시간은 `endDate`에서 구한다.
    case countingDown(FocusWidgetSession, endDate: Date)
    case paused(FocusWidgetSession, remainingSeconds: Int)
    /// 타이머가 끝났다. 잠깐 보여 주고 `ready`로 돌아간다.
    case completed(at: Date)
}

extension FocusWidgetState {
    /// 완료를 보여 주는 시간(초)
    public static let completedDisplaySeconds: TimeInterval = 5

    /// `date`에 보여 줄 상태. 앱이 꺼져 상태를 바꾸지 못해도 시간이 지나면 넘어간다.
    public func resolved(at date: Date) -> FocusWidgetState {
        switch self {
        case let .countingDown(_, endDate) where endDate <= date:
            return FocusWidgetState.completed(at: endDate).resolved(at: date)
        case let .completed(completedAt) where completedAt.addingTimeInterval(Self.completedDisplaySeconds) <= date:
            return .ready
        case .ready, .countingDown, .paused, .completed:
            return self
        }
    }

    /// 지금 상태에서 시간이 지나 다른 상태로 넘어가는 시각. 가까운 것부터 온다.
    public func transitionDates(after date: Date) -> [Date] {
        switch self {
        case let .countingDown(_, endDate):
            return [endDate, endDate.addingTimeInterval(Self.completedDisplaySeconds)].filter { $0 > date }
        case let .completed(completedAt):
            return [completedAt.addingTimeInterval(Self.completedDisplaySeconds)].filter { $0 > date }
        case .ready, .paused:
            return []
        }
    }
}

/// 위젯에서 바로 시작할 때 쓰는 값. 마지막으로 시작한 세션의 목표와 시간이다.
public struct FocusQuickStart: Codable, Equatable, Sendable {
    /// 한 번도 시작하지 않았을 때 쓰는 시간(초)
    public static let defaultDurationSeconds = 25 * 60

    public var goal: String?
    public var durationSeconds: Int

    public init(goal: String? = nil, durationSeconds: Int = FocusQuickStart.defaultDurationSeconds) {
        self.goal = goal
        self.durationSeconds = durationSeconds
    }
}
