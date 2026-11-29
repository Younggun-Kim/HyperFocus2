import ComposableArchitecture
import StoreKit
import UIKit
import UserNotifications

/// 시스템이 띄우는 물음(앱 리뷰, 알림 권한). 띄울지는 시스템이 정하고, 답을 기다리지 않는다.
@DependencyClient
struct SystemPromptClient: Sendable {
    /// 앱 리뷰를 묻는다. 시스템이 횟수를 제한해 띄우지 않을 수 있다.
    var requestReview: @Sendable () async -> Void
    /// 알림 권한을 아직 묻지 않았으면 묻는다. 이미 답했으면 아무 일도 하지 않는다.
    var requestNotificationPermission: @Sendable () async -> Void
}

extension DependencyValues {
    var systemPrompt: SystemPromptClient {
        get { self[SystemPromptClient.self] }
        set { self[SystemPromptClient.self] = newValue }
    }
}

extension SystemPromptClient: DependencyKey {
    static let liveValue = Self(
        requestReview: {
            await MainActor.run {
                let scene = UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .first { $0.activationState == .foregroundActive }
                guard let scene else { return }
                AppStore.requestReview(in: scene)
            }
        },
        requestNotificationPermission: {
            // 화면이 닫혀 부른 쪽이 취소돼도 물음은 끝까지 가도록 따로 돌린다.
            Task.detached {
                let center = UNUserNotificationCenter.current()
                guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
                _ = try? await center.requestAuthorization(options: [.alert, .badge, .sound])
            }
        }
    )
    static let testValue = Self()
    static let previewValue = Self(requestReview: {}, requestNotificationPermission: {})
}
