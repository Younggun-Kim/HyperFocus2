import Dependencies
import Domain
import Testing

/// UseCase는 지금 Repository에 위임만 한다. 위임이 끊기지 않았는지 확인한다.
struct SyncFocusCompletionsUseCaseTests {
    @Test func 저장소에_남은_완료를_보내게_한다() async throws {
        let called = LockIsolated(false)

        try await withDependencies {
            $0.focusSessionRepository.syncPendingCompletions = {
                called.setValue(true)
                return .success(())
            }
        } operation: {
            try await SyncFocusCompletionsUseCase.liveValue.execute().get()
        }

        #expect(called.value)
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.offline) {
            try await withDependencies {
                $0.focusSessionRepository.syncPendingCompletions = { .failure(.offline) }
            } operation: {
                try await SyncFocusCompletionsUseCase.liveValue.execute().get()
            }
        }
    }
}
