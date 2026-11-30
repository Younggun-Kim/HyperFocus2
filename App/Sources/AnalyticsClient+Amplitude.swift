import AmplitudeSwift
import Analytics
import Foundation
import os

// Amplitude SDK에도 `AnalyticsClient`가 있어 모듈 이름을 붙인다.
extension Analytics.AnalyticsClient {
    /// Amplitude로 보내는 구현. 키는 xcconfig(`AMPLITUDE_API_KEY`) → Info.plist로 들어온다.
    ///
    /// 키가 없으면 보내지 않는다. 지표가 꺼질 뿐 앱은 그대로 쓸 수 있어야 한다.
    static func amplitude(bundle: Bundle = .main) -> Self {
        guard
            let apiKey = bundle.object(forInfoDictionaryKey: "AMPLITUDE_API_KEY") as? String,
            !apiKey.isEmpty
        else {
            logger.error("AMPLITUDE_API_KEY가 비어 이벤트를 보내지 않는다. App/Configs/Secrets.xcconfig를 확인한다.")
            return .noop
        }

        let amplitude = Amplitude(configuration: Configuration(
            apiKey: apiKey,
            // 집중을 시작하고 앱을 떠났다가 25~60분 뒤에 돌아온다. 기본값(5분)이면 집중 한 번이
            // 세션 여러 개로 쪼개진다. 가장 긴 목표(60분)와 휴식을 덮도록 90분으로 둔다.
            minTimeBetweenSessionsMillis: 90 * 60 * 1000,
            // 화면 조작과 네트워크까지 자동으로 모으면 직접 정한 이벤트가 묻힌다.
            autocapture: [.sessions, .appLifecycles]
        ))
        // 내부 트래픽을 걸러 볼 수 있게 실행마다 다시 남긴다.
        amplitude.identify(userProperties: AppEnvironment(bundle: bundle).userProperties.mapValues(\.rawValue))

        return Self(
            track: { event in
                amplitude.track(eventType: event.name, eventProperties: event.properties.mapValues(\.rawValue))
            },
            setUserID: { userID in
                amplitude.setUserId(userId: userID)
            },
            setUserProperties: { properties in
                guard !properties.isEmpty else { return }
                amplitude.identify(userProperties: properties.mapValues(\.rawValue))
            }
        )
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "HyperFocus", category: "App")
}

/// 이 실행이 어떤 빌드인지. 사용자 속성으로 남겨 실사용 지표에서 내부 트래픽을 가른다.
struct AppEnvironment: Equatable {
    /// xcconfig의 `APP_ENVIRONMENT` (dev / prod)
    var name: String
    /// 시뮬레이터에서 돌고 있다.
    var isSimulator: Bool
    /// TestFlight로 받은 빌드다.
    var isTestFlight: Bool
    /// 마케팅 버전과 빌드 번호
    var appVersion: String

    /// 개발 빌드, 시뮬레이터, TestFlight는 실사용자가 아니다.
    var isInternal: Bool {
        name != "prod" || isSimulator || isTestFlight
    }

    var userProperties: [String: AnalyticsValue] {
        [
            "environment": .string(name),
            "is_internal": .bool(isInternal),
            "app_version": .string(appVersion),
        ]
    }
}

extension AppEnvironment {
    init(bundle: Bundle) {
        let info = { (key: String) in bundle.object(forInfoDictionaryKey: key) as? String }
        #if targetEnvironment(simulator)
        let isSimulator = true
        #else
        let isSimulator = false
        #endif
        self.init(
            name: info("APP_ENVIRONMENT").flatMap { $0.isEmpty ? nil : $0 } ?? "unknown",
            isSimulator: isSimulator,
            // TestFlight 빌드는 App Store 영수증 대신 샌드박스 영수증을 갖는다.
            isTestFlight: bundle.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt",
            appVersion: "\(info("CFBundleShortVersionString") ?? "?") (\(info("CFBundleVersion") ?? "?"))"
        )
    }
}
