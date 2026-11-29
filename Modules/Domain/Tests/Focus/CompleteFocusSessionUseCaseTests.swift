import Dependencies
import Domain
import Testing

/// UseCase는 지금 Repository에 위임만 한다. 위임이 끊기지 않았는지 확인한다.
struct CompleteFocusSessionUseCaseTests {
    private let completion = FocusSessionCompletion(
        actualDurationSeconds: 1500,
        kind: .timerFinished,
        satisfaction: .good
    )

    @Test func 세션_ID와_끝낸_값을_저장소에_넘기고_결과를_돌려준다() async throws {
        let received = LockIsolated<(String, FocusSessionCompletion)?>(nil)

        let outcome = try await withDependencies {
            $0.focusSessionRepository.completeSession = { id, completion in
                received.setValue((id, completion))
                return .success(.savedOnDevice)
            }
        } operation: {
            try await CompleteFocusSessionUseCase.liveValue.execute("session-1", completion).get()
        }

        #expect(outcome == .savedOnDevice)
        #expect(received.value?.0 == "session-1")
        #expect(received.value?.1 == completion)
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.invalid) {
            try await withDependencies {
                $0.focusSessionRepository.completeSession = { _, _ in .failure(.invalid) }
            } operation: {
                try await CompleteFocusSessionUseCase.liveValue.execute("session-1", completion).get()
            }
        }
    }
}
