/// 사용자 속성의 키. 여기저기 문자열로 적으면 오타 하나로 다른 속성이 생긴다.
public enum AnalyticsUserProperty {
    /// 빌드 환경 (dev / prod)
    public static let environment = "environment"
    /// 개발자나 테스터의 트래픽인지
    public static let isInternal = "is_internal"
    public static let appVersion = "app_version"
    /// 계정 종류 (guest / apple)
    public static let accountType = "account_type"
    /// 알림 권한 (allowed / denied)
    public static let notificationPermission = "notification_permission"
}
