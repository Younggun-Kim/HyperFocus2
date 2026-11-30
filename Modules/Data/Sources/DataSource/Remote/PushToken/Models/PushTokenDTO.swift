struct RegisterPushTokenRequestDTO: Encodable, Sendable, Equatable {
    /// APNs가 준 토큰을 16진수 문자열로 바꾼 값. 서버는 이 값으로 APNs에 직접 보낸다.
    let devicePushToken: String
    /// 서버 값: `IOS`
    let deviceType: String
    var deviceName: String?
    var appVersion: String?
    var osVersion: String?
    var deviceUuid: String?
    var timezone: String?
    var languageCode: String?
}
