import Foundation

/// 받은 푸시 알림에서 앱이 읽는 값.
enum PushNotification {
    /// 서버가 payload에 실어 보내는 알림의 종류. 없으면 `unknown`이다.
    /// 분석 이벤트에 싣는 값이라 길이를 제한한다.
    static func type(from userInfo: [AnyHashable: Any]) -> String {
        let type = (userInfo["type"] as? String) ?? (userInfo["notification_type"] as? String) ?? "unknown"
        return String(type.prefix(64))
    }

    /// APNs가 준 토큰을 서버에 보내는 16진수 문자열로 바꾼다.
    static func tokenString(from deviceToken: Data) -> String {
        deviceToken.map { String(format: "%02x", $0) }.joined()
    }
}
