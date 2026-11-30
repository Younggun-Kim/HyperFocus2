import os
import UIKit
import UserNotifications
import WidgetShared

/// 푸시 알림과 홈 화면 Quick Action을 받으려고 둔다. 둘 다 SwiftUI의 `App`으로는 오지 않는다.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 테스트가 띄운 앱은 토큰을 서버에 등록하지 않는다.
        guard !AppEnvironment().isTestRun else { return true }
        UNUserNotificationCenter.current().delegate = self
        // 토큰은 알림 권한과 상관없이 받는다. 권한은 집중 세션을 끝낸 뒤에 묻는다.
        application.registerForRemoteNotifications()
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        HyperFocusApp.store.send(.view(.pushTokenReceived(PushNotification.tokenString(from: deviceToken))))
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Self.logger.error("푸시 토큰을 받지 못했다: \(String(describing: error))")
    }

    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "HyperFocus", category: "App")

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

// 시스템은 이 메서드들을 메인 스레드가 아닌 곳에서 부를 수 있다. 필요한 값만 꺼내 메인으로 넘긴다.
extension AppDelegate: UNUserNotificationCenterDelegate {
    /// 앱을 보고 있을 때 알림이 왔다. 보고 있어도 배너로 보여 준다.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let type = PushNotification.type(from: notification.request.content.userInfo)
        Task { @MainActor in
            HyperFocusApp.store.send(.view(.notificationReceived(type: type)))
        }
        completionHandler([.banner, .badge, .sound])
    }

    /// 알림을 눌러 앱을 열었다.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let type = PushNotification.type(from: response.notification.request.content.userInfo)
        Task { @MainActor in
            HyperFocusApp.store.send(.view(.notificationOpened(type: type)))
        }
        completionHandler()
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
