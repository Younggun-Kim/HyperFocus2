import Dependencies
import DependenciesMacros

/// 네트워크가 끊겼다가 다시 이어지는 것을 앱 전역 이벤트로 받는다.
@DependencyClient
public struct ObserveNetworkReconnectedUseCase: Sendable {
    public var execute: @Sendable () -> AsyncStream<Void> = { AsyncStream { $0.finish() } }
}

extension DependencyValues {
    public var observeNetworkReconnectedUseCase: ObserveNetworkReconnectedUseCase {
        get { self[ObserveNetworkReconnectedUseCase.self] }
        set { self[ObserveNetworkReconnectedUseCase.self] = newValue }
    }
}

extension ObserveNetworkReconnectedUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.networkStatusRepository) var networkStatusRepository

            return networkStatusRepository.observeNetworkReconnected()
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
