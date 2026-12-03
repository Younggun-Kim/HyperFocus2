import Analytics
import ComposableArchitecture
import Data
import os
import SwiftUI
import WidgetShared

@main
struct HyperFocusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        let environment = AppEnvironment()
        DataModule.migrateLegacyStorage()
        FocusWidgetStore.shared.migrateLegacyValues()
        // Store가 의존성에 처음 접근하기 전에 Data의 live 구현을 등록한다.
        DataModule.bootstrap(isInternalBuild: environment.isInternal)
        Self.prepareAnalytics(environment)
    }

    @MainActor static let store = Store(initialState: RootFeature.State()) {
        RootFeature()
    }

    var body: some Scene {
        WindowGroup {
            RootView(store: Self.store)
        }
    }

    /// 이벤트를 Amplitude로 보내게 한다. 넣지 않으면 아무 데도 보내지 않는다.
    private static func prepareAnalytics(_ environment: AppEnvironment) {
        guard let apiKey = environment.analyticsAPIKey else {
            if !environment.isTestRun {
                logger.error("AMPLITUDE_API_KEY가 비어 이벤트를 보내지 않는다. App/Configs/Secrets.xcconfig를 확인한다.")
            }
            return
        }
        let analyticsClient = AnalyticsClient.amplitude(apiKey: apiKey)
        // 내부 트래픽을 걸러 볼 수 있게 실행마다 다시 남긴다.
        analyticsClient.setUserProperties(environment.userProperties)
        prepareDependencies {
            $0.analyticsClient = analyticsClient
        }
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "HyperFocus", category: "App")
}
