import Analytics
import Domain

extension AnalyticsEvent {
    /// 기록이 없는 화면에서 시작을 눌렀다.
    static let clickLogEmptyStart = Self("click_log_empty_start")

    /// 기록 화면을 봤다. 요약을 받지 못했으면 속성 없이 남긴다. 방문하지 않은 것과 구분된다.
    static func viewLogDashboard(_ dashboard: SessionLogDashboard?) -> Self {
        var properties: [String: AnalyticsValue] = [:]
        properties["today_focus_seconds"] = dashboard?.todayFocusSeconds.map(AnalyticsValue.int)
        properties["today_session_count"] = dashboard?.todaySessionCount.map(AnalyticsValue.int)
        properties["diff_type"] = dashboard?.comparison.map {
            switch $0 {
            case .increase: "INCREASE"
            case .decrease: "DECREASE"
            case .same: "SAME"
            case .none: "NONE"
            }
        }
        return Self("view_log_dashboard", properties: properties)
    }
}
