import AmplitudeSwift
import Analytics

// Amplitude SDK에도 `AnalyticsClient`가 있어 모듈 이름을 붙인다.
extension Analytics.AnalyticsClient {
    /// Amplitude로 보내는 구현
    static func amplitude(apiKey: String) -> Self {
        let amplitude = Amplitude(configuration: Configuration(
            apiKey: apiKey,
            // 집중을 시작하고 앱을 떠났다가 25~60분 뒤에 돌아온다. 기본값(5분)이면 집중 한 번이
            // 세션 여러 개로 쪼개진다. 가장 긴 목표(60분)와 휴식을 덮도록 90분으로 둔다.
            minTimeBetweenSessionsMillis: 90 * 60 * 1000,
            // 화면 조작과 네트워크까지 자동으로 모으면 직접 정한 이벤트가 묻힌다.
            autocapture: [.sessions, .appLifecycles]
        ))

        return Self(
            track: { event in
                amplitude.track(eventType: event.name, eventProperties: event.properties.mapValues(\.sdkValue))
            },
            setUserID: { userID in
                amplitude.setUserId(userId: userID)
            },
            setUserProperties: { properties in
                guard !properties.isEmpty else { return }
                amplitude.identify(userProperties: properties.mapValues(\.sdkValue))
            }
        )
    }
}
