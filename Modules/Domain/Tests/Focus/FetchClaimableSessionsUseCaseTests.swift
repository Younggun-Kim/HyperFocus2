import Dependencies
import Domain
import Foundation
import Testing

/// UseCase는 지금 Repository에 위임만 한다. 위임이 끊기지 않았는지 확인한다.
struct FetchClaimableSessionsUseCaseTests {
    @Test func 되찾을_세션을_저장소에서_돌려준다() async throws {
        let claimable = FocusSession(
            id: "claimable",
            actualDurationSeconds: 2764,
            startedAt: Date(timeIntervalSince1970: 0)
        )
        let stored = [claimable]

        let sessions = try await withDependencies {
            $0.focusSessionRepository.fetchClaimableSessions = { .success(stored) }
        } operation: {
            try await FetchClaimableSessionsUseCase.liveValue.execute().get()
        }

        #expect(sessions == stored)
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.offline) {
            try await withDependencies {
                $0.focusSessionRepository.fetchClaimableSessions = { .failure(.offline) }
            } operation: {
                try await FetchClaimableSessionsUseCase.liveValue.execute().get()
            }
        }
    }
}
