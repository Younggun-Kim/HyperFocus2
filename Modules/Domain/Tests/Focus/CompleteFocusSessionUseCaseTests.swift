import Dependencies
import Domain
import Foundation
import Testing

struct CompleteFocusSessionUseCaseTests {
    private let session = FocusSession(id: "session-1", startedAt: Date(timeIntervalSince1970: 0))
    private let completion = FocusSessionCompletion(
        actualDurationSeconds: 1500,
        kind: .timerFinished,
        satisfaction: .good
    )

    @Test func 세션과_끝낸_값_마지막으로_쓴_배경음을_저장소에_넘기고_결과를_돌려준다() async throws {
        let received = LockIsolated<(FocusSession, FocusSessionCompletion, FocusSound.ID?)?>(nil)

        let outcome = try await withDependencies {
            $0.focusSoundRepository.fetchLastUsedBackgroundID = { .success("rain") }
            $0.focusSessionRepository.completeSession = { session, completion, ambientSoundID in
                received.setValue((session, completion, ambientSoundID))
                return .success(.savedOnDevice)
            }
        } operation: {
            try await CompleteFocusSessionUseCase.liveValue.execute(session, completion).get()
        }

        #expect(outcome == .savedOnDevice)
        #expect(received.value?.0 == session)
        #expect(received.value?.1 == completion)
        #expect(received.value?.2 == "rain")
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.invalid(statusCode: nil)) {
            try await withDependencies {
                $0.focusSoundRepository.fetchLastUsedBackgroundID = { .success(nil) }
                $0.focusSessionRepository.completeSession = { _, _, _ in .failure(.invalid(statusCode: nil)) }
            } operation: {
                try await CompleteFocusSessionUseCase.liveValue.execute(session, completion).get()
            }
        }
    }
}
