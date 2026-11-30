import Dependencies
import Domain
import Foundation
import Testing

struct AbandonFocusSessionUseCaseTests {
    private let session = FocusSession(
        id: "session-1",
        actualDurationSeconds: 95,
        startedAt: Date(timeIntervalSince1970: 0)
    )

    @Test func 사용자가_그만둔_것으로_이유와_마지막으로_쓴_배경음을_함께_넘긴다() async throws {
        let received = LockIsolated<(FocusSession, FocusSessionEndReason, FocusSound.ID?)?>(nil)

        try await withDependencies {
            $0.focusSoundRepository.fetchLastUsedBackgroundID = { .success("rain") }
            $0.focusSessionRepository.abandonSession = { session, reason, ambientSoundID in
                received.setValue((session, reason, ambientSoundID))
                return .success(())
            }
        } operation: {
            try await AbandonFocusSessionUseCase.liveValue.execute(session, .mindWandered).get()
        }

        #expect(received.value?.0 == session)
        #expect(received.value?.1 == .userAbandoned(.mindWandered))
        #expect(received.value?.2 == "rain")
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.offline) {
            try await withDependencies {
                $0.focusSoundRepository.fetchLastUsedBackgroundID = { .success(nil) }
                $0.focusSessionRepository.abandonSession = { _, _, _ in .failure(.offline) }
            } operation: {
                try await AbandonFocusSessionUseCase.liveValue.execute(session, .discarded).get()
            }
        }
    }
}
