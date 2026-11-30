import UIKit
import WidgetShared

/// 홈 화면 Quick Action을 받으려고 둔다. Quick Action은 SwiftUI의 `onOpenURL`로 오지 않고 scene delegate로만 온다.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// 앱이 꺼져 있을 때 누른 Quick Action
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        if let shortcutItem = options.shortcutItem {
            _ = handle(shortcutItem)
        }
    }

    /// 앱이 켜져 있을 때 누른 Quick Action
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(handle(shortcutItem))
    }

    /// 위젯을 눌렀을 때와 같은 길로 시작한다. 어디서 열었는지 남기려고 액션은 따로 둔다.
    private func handle(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        guard shortcutItem.type == FocusDeepLink.startShortcutType else { return false }
        HyperFocusApp.store.send(.view(.quickActionTapped))
        return true
    }
}
