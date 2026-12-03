import Dependencies
import DependenciesMacros

/// 이 기기의 네트워크 연결 상태를 알린다.
@DependencyClient
public struct NetworkStatusRepository: Sendable {
    /// 연결이 끊겼다가 다시 이어질 때마다 한 번씩 알린다. 구독할 때 이미 연결돼 있던 것은 알리지 않는다.
    public var observeNetworkReconnected: @Sendable () -> AsyncStream<Void> = { AsyncStream { $0.finish() } }
}

extension DependencyValues {
    public var networkStatusRepository: NetworkStatusRepository {
        get { self[NetworkStatusRepository.self] }
        set { self[NetworkStatusRepository.self] = newValue }
    }
}

extension NetworkStatusRepository: TestDependencyKey {
    public static let testValue = Self()
}
