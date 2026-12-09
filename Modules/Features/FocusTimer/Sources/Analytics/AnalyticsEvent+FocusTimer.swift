import Analytics
import Domain

/// 세션을 시작할 때 홈에서 무엇을 건드렸는지. 시작 이벤트에 함께 싣는다.
struct FocusStartContext: Equatable, Sendable {
    /// 목표를 어디서 얻었는지
    enum TitleSource: String, Sendable {
        /// 추천 칩을 눌러 목표와 시간을 함께 받았다.
        case reasonChip = "reason_chip"
        /// 직접 적었다.
        case custom
        /// 목표 없이 시작했다.
        case none = "default"
    }

    var titleSource: TitleSource
    /// 미리 골라 둔 시간을 사용자가 바꿨다.
    var isTimeCustomized: Bool

    /// 위젯이나 Quick Action처럼 홈을 거치지 않고 시작했다.
    static let untouched = Self(titleSource: .none, isTimeCustomized: false)
}

// MARK: - 홈

extension AnalyticsEvent {
    /// 홈이 보였다. 기록이 있는 사용자인지와 그것을 무엇으로 알았는지 싣는다.
    static func viewHome(history: FocusHistory?) -> Self {
        let source: AnalyticsValue =
            switch history {
            case .reported: "server"
            case .inferred: "suggestion_type"
            case nil: "unavailable"
            }
        return Self(
            "view_home",
            properties: [
                "load_status": history == nil ? "error" : "success",
                "has_history": .bool(history?.hasHistory ?? false),
                "history_source": source,
            ]
        )
    }

    /// 시간 추천을 받지 못해 기본 시간을 썼다.
    static func suggestionTimesFallback(reason: String) -> Self {
        Self("suggestion_times_fallback", properties: ["reason": .string(reason)])
    }

    /// 재생 버튼을 눌렀다. `start_focus_session`과의 차이가 시작하지 못한 비율이다.
    static func clickStartFocus(
        hasGoalText: Bool,
        context: FocusStartContext,
        targetDurationSeconds: Int?
    ) -> Self {
        var properties: [String: AnalyticsValue] = [
            "has_goal_text": .bool(hasGoalText),
            "title_source": .string(context.titleSource.rawValue),
            "time_customized": .bool(context.isTimeCustomized),
        ]
        properties["target_duration"] = targetDurationSeconds.map(AnalyticsValue.int)
        return Self("click_start_focus", properties: properties)
    }

    /// 눌렀는데 고른 시간이 없어 시작하지 못했다.
    /// 세션을 시작하지 못하게 막은 이유
    enum StartBlockReason {
        case noTimeSelected
        case invalidGoal
    }

    static func startFocusBlocked(_ reason: StartBlockReason, hasGoalText: Bool) -> Self {
        let reasonValue: AnalyticsValue =
            switch reason {
            case .noTimeSelected: "no_time_selected"
            case .invalidGoal: "invalid_goal"
            }
        return Self("start_focus_blocked", properties: ["reason": reasonValue, "has_goal_text": .bool(hasGoalText)])
    }

    static func startFocusFailed(reason: String, targetDurationSeconds: Int) -> Self {
        Self("start_focus_failed", properties: ["reason": .string(reason), "target_duration": .int(targetDurationSeconds)])
    }

    static func selectFocusTime(durationSeconds: Int) -> Self {
        Self("select_focus_time", properties: ["duration_seconds": .int(durationSeconds)])
    }

    /// 목표를 건드렸다. 홈이 보일 때마다 한 번만 보낸다.
    static func inputFocusGoal(fromSuggestion: Bool) -> Self {
        Self("input_focus_goal", properties: ["source": fromSuggestion ? "history_chip" : "typed"])
    }

    static func startFocusSession(_ session: FocusSession, context: FocusStartContext) -> Self {
        var properties: [String: AnalyticsValue] = [
            "title_source": .string(context.titleSource.rawValue),
            "time_customized": .bool(context.isTimeCustomized),
            "session_type": "solo",
            // 시간은 추천 칩으로만 고른다.
            "input_method": "CHIP",
        ]
        properties["target_duration"] = session.targetDurationSeconds.map(AnalyticsValue.int)
        return .session("start_focus_session", session, properties)
    }

    /// 끝을 보고하지 못한 지난 세션의 집중 시간을 되찾았다.
    static func claimPastSession(_ session: FocusSession) -> Self {
        .session("claim_past_session", session, ["actual_duration": .int(session.actualDurationSeconds)])
    }
}

// MARK: - 집중 화면

extension AnalyticsEvent {
    static func sessionPause(_ session: FocusSession, elapsedSeconds: Int) -> Self {
        .session("session_pause", session, ["elapsed_time": .int(elapsedSeconds), "source": "app"])
    }

    static func sessionResume(_ session: FocusSession, elapsedSeconds: Int) -> Self {
        .session("session_resume", session, ["elapsed_time": .int(elapsedSeconds)])
    }

    /// 집중 화면에서 목표 시간을 바꿨다. 서버가 받았을 때만 보낸다.
    static func changeFocusTime(fromSeconds: Int, toSeconds: Int, elapsedSeconds: Int, isPaused: Bool) -> Self {
        Self(
            "change_focus_time",
            properties: [
                "from_seconds": .int(fromSeconds),
                "to_seconds": .int(toSeconds),
                "elapsed_seconds": .int(elapsedSeconds),
                "is_paused": .bool(isPaused),
            ]
        )
    }

    /// 세션을 하다 앱을 떠났다. 여기서 앱이 꺼지면 이것이 마지막 이벤트다.
    static func sessionBackgrounded(_ session: FocusSession, elapsedSeconds: Int) -> Self {
        .session("session_backgrounded", session, ["elapsed_time": .int(elapsedSeconds)])
    }

    /// 어떻게 끝낼지 묻는 알림을 띄웠다.
    static func viewStopAlert(_ session: FocusSession, elapsedSeconds: Int, isEarly: Bool) -> Self {
        .session(
            "view_stop_alert",
            session,
            ["alert_type": .alertType(isEarly: isEarly), "elapsed_time": .int(elapsedSeconds)]
        )
    }

    static func viewSessionCompletedSheet(_ session: FocusSession, elapsedSeconds: Int, isEarly: Bool) -> Self {
        .session(
            "view_session_completed_sheet",
            session,
            ["alert_type": .alertType(isEarly: isEarly), "elapsed_time": .int(elapsedSeconds)]
        )
    }

    /// 세션을 그만뒀다. 일찍 그만뒀으면 고른 이유 대신 `warm_up`으로 남긴다.
    static func clickSessionDiscard(
        _ session: FocusSession,
        reason: FocusAbandonReason,
        elapsedSeconds: Int,
        isEarly: Bool
    ) -> Self {
        let reasonValue: AnalyticsValue =
            if isEarly {
                "warm_up"
            } else {
                switch reason {
                case .mindWandered: "internal"
                case .interrupted: "external"
                case .discarded: "none"
                }
            }
        return .session("click_session_discard", session, ["reason": reasonValue, "elapsed_time": .int(elapsedSeconds)])
    }

    /// 사용자가 그만둬서 세션이 끝났다. `start_focus_session`과 짝이 맞는다.
    static func endFocusSessionAbandoned(_ session: FocusSession, elapsedSeconds: Int) -> Self {
        var properties: [String: AnalyticsValue] = [
            "end_reason": "abandoned_by_user",
            "actual_duration": .int(elapsedSeconds),
            "session_type": "solo",
        ]
        properties["target_duration"] = session.targetDurationSeconds.map(AnalyticsValue.int)
        return .session("end_focus_session", session, properties)
    }

    /// 새 세션을 막고 있던 세션을 앱이 정리했다. 사용자의 포기로 세지 않는다.
    static func endFocusSessionZombieCleanup(_ session: FocusSession) -> Self {
        var properties: [String: AnalyticsValue] = [
            "end_reason": "zombie_cleanup",
            "actual_duration": .int(session.actualDurationSeconds),
            "session_type": "solo",
        ]
        properties["target_duration"] = session.targetDurationSeconds.map(AnalyticsValue.int)
        return .session("end_focus_session", session, properties)
    }

    static func viewMotivationToast(_ milestone: FocusMilestone, session: FocusSession) -> Self {
        .session(
            "view_motivation_toast",
            session,
            ["milestone_minute": .int(milestone.minute), "message_id": .string(milestone.id)]
        )
    }

    static func clickSessionFeedback(_ satisfaction: FocusSatisfaction, session: FocusSession) -> Self {
        let value: AnalyticsValue =
            switch satisfaction {
            case .hyperfocus: "hyperfocus"
            case .good: "good"
            case .distracted: "distracted"
            }
        return .session("click_session_feedback", session, ["satisfaction": value])
    }

    /// 공유 카드를 꺼냈다. 어디로 보냈는지는 알 수 없다.
    static func shareFocusCard(_ session: FocusSession, elapsedSeconds: Int) -> Self {
        .session(
            "share_focus_card",
            session,
            [
                "actual_duration": .int(elapsedSeconds),
                "target_duration": .int(session.targetDurationSeconds ?? 0),
                "has_goal_text": .bool(session.goal?.isEmpty == false),
            ]
        )
    }

    static let backgroundSoundSelected = Self(
        "change_app_setting",
        properties: ["setting_name": "background_sound", "is_on": true]
    )
}

// MARK: - 세션을 끝낸 뒤의 물음

extension AnalyticsEvent {
    /// 앱 리뷰를 물으려 했다. 묻지 않았으면 이유를 싣는다. 사용자가 리뷰를 남겼는지는 알 수 없다.
    /// - Parameter isRequested: 시스템에 청했다. 묻기로 했는데 false면 물을 화면이 없었다.
    static func requestAppReview(_ decision: ReviewPromptDecision, isRequested: Bool) -> Self {
        let outcome: AnalyticsValue =
            switch decision.verdict {
            case .prompt: isRequested ? "requested" : "no_foreground_scene"
            case .notEnoughSessions: "not_enough_completions"
            case .distracted: "negative_satisfaction"
            case .alreadyPromptedThisVersion: "already_asked_this_version"
            case .internalTraffic: "internal_traffic"
            }
        return Self(
            "request_app_review",
            properties: ["completed_session_count": .int(decision.completedSessionCount), "outcome": outcome]
        )
    }

    /// 알림 권한을 물은 결과. 실제로 물었을 때만 보낸다.
    /// - Parameter status: `allowed`, `denied`, `error`
    static func grantNotificationPermission(status: String) -> Self {
        Self("grant_permission", properties: ["type": "notification", "status": .string(status)])
    }
}

extension [String: AnalyticsValue] {
    /// 알림 권한을 사용자 속성으로 남길 때 쓴다.
    static func notificationPermission(isAllowed: Bool) -> Self {
        [AnalyticsUserProperty.notificationPermission: isAllowed ? "allowed" : "denied"]
    }
}

// MARK: - 휴식

extension AnalyticsEvent {
    static func startRestTimer(_ session: FocusSession) -> Self {
        .session("start_rest_timer", session)
    }

    /// - Parameter reason: `skipped`, `nextTask`, `resume_flow`, `extended`
    static func endRestTimer(_ session: FocusSession, reason: String, elapsedSeconds: Int) -> Self {
        .session("end_rest_timer", session, ["end_reason": .string(reason), "elapsed_time": .int(elapsedSeconds)])
    }
}

// MARK: - 공통

private extension AnalyticsEvent {
    /// 세션에 붙는 이벤트. 기기에서만 만든 세션은 `is_offline`으로 걸러 볼 수 있게 한다.
    static func session(
        _ name: String,
        _ session: FocusSession,
        _ properties: [String: AnalyticsValue] = [:]
    ) -> Self {
        var properties = properties
        properties["session_id"] = .string(session.id)
        if session.isLocal {
            properties["is_offline"] = true
        }
        return Self(name, properties: properties)
    }
}

private extension AnalyticsValue {
    static func alertType(isEarly: Bool) -> Self {
        isEarly ? "under_3m" : "over_3m"
    }
}
