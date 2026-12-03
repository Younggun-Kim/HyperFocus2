import Domain
import Testing
@testable import Data

struct NetworkStatusRepositoryTests {
    @Test(arguments: [
        ([true], 0),
        ([false], 0),
        ([false, true], 1),
        ([true, true], 0),
        ([true, false, true], 1),
        ([false, true, true], 1),
        ([false, true, false, true], 2),
    ])
    func 끊겼다가_다시_이어질_때만_알린다(changes: [Bool], expected: Int) async {
        let repository = NetworkStatusRepository.live {
            AsyncStream { continuation in
                changes.forEach { continuation.yield($0) }
                continuation.finish()
            }
        }

        var count = 0
        for await _ in repository.observeNetworkReconnected() { count += 1 }
        #expect(count == expected)
    }
}
