import Analytics
import ComposableArchitecture
import Data
import SwiftUI

@main
struct HyperFocusApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // Store가 의존성에 처음 접근하기 전에 Data의 live 구현을 등록한다.
        DataModule.bootstrap()
        // 이벤트를 Amplitude로 보낸다. 넣지 않으면 아무 데도 보내지 않는다.
        prepareDependencies {
            $0.analyticsClient = .amplitude()
        }
    }

    @MainActor static let store = Store(initialState: RootFeature.State()) {
        RootFeature()
    }

    var body: some Scene {
        WindowGroup {
            RootView(store: Self.store)
        }
    }
}
