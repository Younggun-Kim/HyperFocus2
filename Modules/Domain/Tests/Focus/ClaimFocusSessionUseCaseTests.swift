import Dependencies
import Domain
import Foundation
import Testing

/// UseCase는 지금 Repository에 위임만 한다. 위임이 끊기지 않았는지 확인한다.
struct ClaimFocusSessionUseCaseTests {
    @Test func 되찾기는_세션_ID를_저장소에_넘기고_남긴_세션을_돌려준다() async throws {
        let received = LockIsolated<String?>(nil)
        let claimed = FocusSession(id: "claimable", actualDurationSeconds: 2764, startedAt: Date(timeIntervalSince1970: 0))

        let session = try await withDependencies {
            $0.focusSessionRepository.claimSession = { id in
                received.setValue(id)
                return .success(claimed)
            }
        } operation: {
            try await ClaimFocusSessionUseCase.liveValue.execute("claimable").get()
        }

        #expect(received.value == "claimable")
        #expect(session == claimed)
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.offline) {
            try await withDependencies {
                $0.focusSessionRepository.claimSession = { _ in .failure(.offline) }
            } operation: {
                try await ClaimFocusSessionUseCase.liveValue.execute("claimable").get()
            }
        }
    }
}
