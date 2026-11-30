import Dependencies
import Domain
import Foundation
import Testing

struct FetchCurrentFocusSessionUseCaseTests {
    private let current = FocusSession(
        id: "current",
        targetDurationSeconds: 1500,
        actualDurationSeconds: 300,
        startedAt: Date(timeIntervalSince1970: 0)
    )

    @Test func 기기에_남은_완료를_먼저_보낸_뒤_진행_중인_세션을_돌려준다() async throws {
        let calls = LockIsolated<[String]>([])

        let session = try await withDependencies {
            $0.focusSessionRepository.syncPendingCompletions = {
                calls.withValue { $0.append("sync") }
                return .success(())
            }
            $0.focusSessionRepository.fetchCurrentSession = { [current] in
                calls.withValue { $0.append("fetch") }
                return .success(current)
            }
        } operation: {
            try await FetchCurrentFocusSessionUseCase.liveValue.execute().get()
        }

        #expect(session == current)
        #expect(calls.value == ["sync", "fetch"])
    }

    @Test func 보내지_못한_완료가_남으면_세션을_찾지_않고_그_에러를_돌려준다() async {
        let fetched = LockIsolated(false)

        let result = await withDependencies {
            $0.focusSessionRepository.syncPendingCompletions = { .failure(.offline) }
            $0.focusSessionRepository.fetchCurrentSession = { [current] in
                fetched.setValue(true)
                return .success(current)
            }
        } operation: {
            await FetchCurrentFocusSessionUseCase.liveValue.execute()
        }

        #expect(result == .failure(.offline))
        #expect(!fetched.value)
    }

    @Test func 진행_중인_세션이_없으면_저장소의_에러를_그대로_돌려준다() async {
        let result = await withDependencies {
            $0.focusSessionRepository.syncPendingCompletions = { .success(()) }
            $0.focusSessionRepository.fetchCurrentSession = { .failure(.notFound) }
        } operation: {
            await FetchCurrentFocusSessionUseCase.liveValue.execute()
        }

        #expect(result == .failure(.notFound))
    }
}
