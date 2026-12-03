import Dependencies
import Domain
import Foundation
import Network

extension NetworkStatusRepository: @retroactive DependencyKey {
    public static let liveValue = live(connectivity: pathMonitorConnectivity)

    /// - Parameter connectivity: 연결 상태가 바뀔 때마다 연결됐는지를 보내는 스트림을 만든다.
    static func live(connectivity: @escaping @Sendable () -> AsyncStream<Bool>) -> Self {
        Self(
            observeNetworkReconnected: {
                AsyncStream { continuation in
                    let task = Task {
                        var detector = ReconnectionDetector()
                        for await isConnected in connectivity() where detector.update(isConnected: isConnected) {
                            continuation.yield()
                        }
                        continuation.finish()
                    }
                    continuation.onTermination = { _ in task.cancel() }
                }
            }
        )
    }

    /// `NWPathMonitor`가 알리는 경로 변화를 연결 여부로 바꿔 보낸다.
    private static func pathMonitorConnectivity() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                continuation.yield(path.status == .satisfied)
            }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: "HyperFocus.NetworkStatus"))
        }
    }
}
