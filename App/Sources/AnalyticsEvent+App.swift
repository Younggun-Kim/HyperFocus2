import Analytics
import BaseFeature
import Domain

extension AnalyticsEvent {
    static func viewTab(_ tab: RootFeature.Tab) -> Self {
        let name: AnalyticsValue =
            switch tab {
            case .timer: "focus"
            case .log: "log"
            }
        return Self("view_tab", properties: ["tab": name])
    }

    /// 바로 시작해 달라며 앱을 연 곳.
    /// - Parameter source: `widget`, `quick_action`, `notification`
    static func appLaunched(source: String) -> Self {
        Self("app_launched", properties: ["launch_source": .string(source)])
    }

    /// 앱을 보고 있을 때 푸시 알림이 왔다.
    static func notificationReceived(type: String) -> Self {
        Self("notification_received", properties: ["notification_type": .string(type), "is_foreground": true])
    }

    /// 푸시 알림을 눌러 앱을 열었다.
    static func notificationOpened(type: String) -> Self {
        Self("notification_opened", properties: ["notification_type": .string(type), "is_foreground": false])
    }

    /// 앱을 켜다 실패했다. 실패해도 메인으로는 넘어간다.
    /// - Parameters:
    ///   - stage: `version_check` 또는 `login`
    ///   - attempt: 이번 실행에서 몇 번째 실패인지
    static func appLaunchBlocked(stage: String, reason: String, attempt: Int) -> Self {
        Self(
            "app_launch_blocked",
            properties: ["stage": .string(stage), "reason": .string(reason), "attempt": .int(attempt)]
        )
    }
}

// MARK: - 세션 완료

extension AnalyticsEvent {
    /// 세션 완료 한 건에 생긴 일로 남길 이벤트들.
    ///
    /// 세션이 서버 기록에 남으면 `end_focus_session`을 남긴다. `start_focus_session`과 짝이 맞는 이벤트다.
    /// 서버가 완료로 인정하지 않은 세션(너무 짧음)은 `abandoned_by_server`로 남는다.
    static func focusCompletion(_ report: FocusCompletionReport) -> [Self] {
        switch report.event {
        case let .recorded(accepted):
            let completed = Self.session(
                "complete_focus_session",
                report,
                [
                    "finish_type": report.kind == .timerFinished ? "natural" : "early_save",
                    "target_duration": .int(report.targetDurationSeconds ?? 0),
                    "session_type": "solo",
                ]
            )
            return (accepted ? [completed] : []) + [endFocusSession(report, accepted: accepted)]

        case let .deferred(reason, pendingCount):
            return [
                .session(
                    "session_complete_deferred",
                    report,
                    ["reason": .string(reason.analyticsReason), "queued_count": .int(pendingCount)]
                ),
            ]

        case let .synced(accepted, delaySeconds):
            return [
                .session(
                    "session_complete_synced",
                    report,
                    ["delay_seconds": .int(delaySeconds), "accepted_by_server": .bool(accepted)]
                ),
                endFocusSession(report, accepted: accepted),
            ]

        case let .dropped(reason):
            let reasonValue: AnalyticsValue =
                switch reason {
                case .expired: "expired"
                case .rejected: "gone"
                case .missingStart: "missing_create_fields"
                }
            return [.session("session_complete_dropped", report, ["reason": reasonValue])]
        }
    }

    private static func endFocusSession(_ report: FocusCompletionReport, accepted: Bool) -> Self {
        var properties: [String: AnalyticsValue] = [
            "end_reason": accepted ? "completed" : "abandoned_by_server",
            "session_type": "solo",
        ]
        properties["target_duration"] = report.targetDurationSeconds.map(AnalyticsValue.int)
        return .session("end_focus_session", report, properties)
    }

    /// 기기에서만 만든 세션은 `is_offline`으로 걸러 볼 수 있게 한다.
    private static func session(
        _ name: String,
        _ report: FocusCompletionReport,
        _ properties: [String: AnalyticsValue]
    ) -> Self {
        var properties = properties
        properties["session_id"] = .string(report.sessionID)
        properties["actual_duration"] = .int(report.actualDurationSeconds)
        if FocusSession.isLocal(id: report.sessionID) {
            properties["is_offline"] = true
        }
        return Self(name, properties: properties)
    }
}
