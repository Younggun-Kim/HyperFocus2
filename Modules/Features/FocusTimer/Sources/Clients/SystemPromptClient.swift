import ComposableArchitecture
import StoreKit
import UIKit
import UserNotifications

/// 알림 권한을 물은 결과.
enum NotificationPermissionResult: Equatable, Sendable {
    /// 이미 답한 적이 있어 묻지 않았다.
    case decided(isAllowed: Bool)
    /// 물었고 사용자가 답했다.
    case answered(isAllowed: Bool)
    /// 묻지 못했다.
    case failed
}

/// 시스템이 띄우는 물음(앱 리뷰, 알림 권한). 띄울지는 시스템이 정하고, 답을 기다리지 않는다.
@DependencyClient
struct SystemPromptClient: Sendable {
    /// 앱 리뷰를 묻는다. 시스템이 횟수를 제한해 띄우지 않을 수 있다.
    /// 물을 화면이 없어 청하지도 못했으면 false를 돌려준다.
    var requestReview: @Sendable () async -> Bool = { false }
    /// 알림 권한을 아직 묻지 않았으면 묻는다. 이미 답했으면 묻지 않는다.
    /// 답을 기다리지 않고 돌아오고, 결과는 나중에 `onResult`로 알린다.
    var requestNotificationPermission:
        @Sendable (_ onResult: @escaping @Sendable (NotificationPermissionResult) -> Void) async -> Void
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
                guard let scene else { return false }
                AppStore.requestReview(in: scene)
                return true
            }
        },
        requestNotificationPermission: { onResult in
            // 화면이 닫혀 부른 쪽이 취소돼도 물음은 끝까지 가도록 따로 돌린다.
            Task.detached {
                let center = UNUserNotificationCenter.current()
                switch await center.notificationSettings().authorizationStatus {
                case .notDetermined:
                    do {
                        onResult(.answered(isAllowed: try await center.requestAuthorization(options: [.alert, .badge, .sound])))
                    } catch {
                        onResult(.failed)
                    }
                case .denied:
                    onResult(.decided(isAllowed: false))
                default:
                    onResult(.decided(isAllowed: true))
                }
            }
        }
    )
    static let testValue = Self()
    static let previewValue = Self(requestReview: { true }, requestNotificationPermission: { _ in })
}
