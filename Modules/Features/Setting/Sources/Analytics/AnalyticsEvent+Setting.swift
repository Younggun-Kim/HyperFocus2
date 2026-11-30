import Analytics
import Domain

extension AnalyticsEvent {
    static func viewSetting(isAppleUser: Bool) -> Self {
        Self("view_setting", properties: ["account_status": isAppleUser ? "user" : "guest"])
    }

    static func changeAppSetting(_ setting: SettingMenuType.DeviceSetting, isOn: Bool) -> Self {
        let name: AnalyticsValue =
            switch setting {
            case .sound: "sound"
            case .haptic: "haptic"
            case .alarm: "alarm"
            }
        return Self("change_app_setting", properties: ["setting_name": name, "is_on": .bool(isOn)])
    }

    static let clickLoginStart = Self("click_login_start", properties: ["method": "apple"])

    /// 익명 계정에 Apple 계정을 연동했다.
    static let convertAccount = Self(
        "convert_account",
        properties: ["prev_status": "guest", "curr_status": "apple", "source": "settings"]
    )

    static let clickLogout = Self("click_logout")

    /// - Parameter confirmed: 확인 알림에서 삭제까지 눌렀다. 아니면 탈퇴 메뉴를 누른 것이다.
    static func clickDeleteAccount(confirmed: Bool) -> Self {
        Self("click_delete_account", properties: ["step": confirmed ? "confirm" : "attempt"])
    }

    static let viewFeedbackSheet = Self("view_feedback_sheet")

    /// 적은 글은 보내지 않는다. 길이만 남긴다.
    static func clickFeedbackSend(_ category: FeedbackCategory, textLength: Int) -> Self {
        let categoryValue: AnalyticsValue =
            switch category {
            case .featureIdea: "feature"
            case .bugReport: "bug"
            case .other: "other"
            }
        return Self("click_feedback_send", properties: ["category": categoryValue, "text_length": .int(textLength)])
    }
}
