import Analytics
import Foundation

/// 이 실행이 어떤 빌드이고 어디서 돌고 있는지. 분석 도구에 무엇을 보낼지 여기서 정한다.
struct AppEnvironment: Equatable {
    /// xcconfig의 `APP_ENVIRONMENT` (dev / prod)
    var name: String
    /// 시뮬레이터에서 돌고 있다.
    var isSimulator: Bool
    /// TestFlight로 받은 빌드다.
    var isTestFlight: Bool
    /// 유닛 테스트의 호스트이거나 UI 테스트가 띄운 앱이다.
    var isTestRun: Bool
    /// 마케팅 버전과 빌드 번호
    var appVersion: String
    /// xcconfig의 `AMPLITUDE_API_KEY`. 비어 있을 수 있다.
    var amplitudeAPIKey: String

    /// 개발 빌드, 시뮬레이터, TestFlight는 실사용자가 아니다.
    var isInternal: Bool {
        name != "prod" || isSimulator || isTestFlight
    }

    /// 이벤트를 보낼 때 쓰는 키. nil이면 보내지 않는다.
    /// 테스트를 돌릴 때마다 세션 이벤트가 쌓이지 않게 테스트 실행 중에는 보내지 않는다.
    var analyticsAPIKey: String? {
        isTestRun || amplitudeAPIKey.isEmpty ? nil : amplitudeAPIKey
    }

    /// 실사용 지표에서 내부 트래픽을 가르는 사용자 속성
    var userProperties: [String: AnalyticsValue] {
        [
            AnalyticsUserProperty.environment: .string(name),
            AnalyticsUserProperty.isInternal: .bool(isInternal),
            AnalyticsUserProperty.appVersion: .string(appVersion),
        ]
    }
}

extension AppEnvironment {
    /// UI 테스트가 앱을 띄울 때 넘기는 실행 인자
    static let uiTestingArgument = "-uiTesting"

    init(bundle: Bundle = .main, processInfo: ProcessInfo = .processInfo) {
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
            isTestRun: processInfo.environment["XCTestConfigurationFilePath"] != nil
                || processInfo.arguments.contains(Self.uiTestingArgument),
            appVersion: "\(info("CFBundleShortVersionString") ?? "?") (\(info("CFBundleVersion") ?? "?"))",
            amplitudeAPIKey: info("AMPLITUDE_API_KEY") ?? ""
        )
    }
}
