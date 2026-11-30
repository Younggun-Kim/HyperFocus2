import Domain
import Foundation
import Synchronization

/// 세션 완료에 생긴 일을 구독자 모두에게 알린다.
///
/// `AsyncStream` 하나는 구독자 하나에게만 값을 주므로, 구독할 때마다 스트림을 새로 만들어 따로 보낸다.
/// 구독이 끝나면(Task 취소 등) 목록에서 빠진다.
final class FocusCompletionReportBroadcaster: Sendable {
    private let continuations = Mutex<[UUID: AsyncStream<FocusCompletionReport>.Continuation]>([:])

    /// 지금부터 생기는 일을 받는 스트림. 하나도 빠뜨리지 않게 받을 때까지 쌓아 둔다.
    func stream() -> AsyncStream<FocusCompletionReport> {
        let (stream, continuation) = AsyncStream<FocusCompletionReport>.makeStream()
        let id = UUID()
        continuations.withLock { $0[id] = continuation }
        continuation.onTermination = { [weak self] _ in
            self?.continuations.withLock { _ = $0.removeValue(forKey: id) }
        }
        return stream
    }

    func notify(_ report: FocusCompletionReport) {
        let subscribers = continuations.withLock { Array($0.values) }
        for continuation in subscribers {
            continuation.yield(report)
        }
    }
}
