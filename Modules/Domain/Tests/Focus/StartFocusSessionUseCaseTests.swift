import Dependencies
import Domain
import Foundation
import Testing

struct StartFocusSessionUseCaseTests {
    private let request = FocusSessionStart(goal: "Reading", targetDurationSeconds: 1500)
    private let session = FocusSession(id: "new", startedAt: Date(timeIntervalSince1970: 0))
    private let staleSession = FocusSession(
        id: "stale",
        actualDurationSeconds: 120,
        startedAt: Date(timeIntervalSince1970: 0)
    )

    @Test func 시작한_세션을_돌려준다() async {
        let result = await withDependencies {
            $0.focusSessionRepository.startSession = { [session] _ in .success(session) }
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }

        #expect(result == .success(session))
    }

    @Test func 남은_세션에_막히면_정리하고_다시_시작한다() async {
        let startCount = LockIsolated(0)
        let abandoned = LockIsolated<(FocusSession, FocusSessionEndReason)?>(nil)

        let result = await withDependencies {
            $0.focusSessionRepository.startSession = { [session] _ in
                startCount.withValue { $0 += 1 }
                return startCount.value == 1 ? .failure(.conflict) : .success(session)
            }
            $0.focusSessionRepository.fetchCurrentSession = { [staleSession] in .success(staleSession) }
            $0.focusSessionRepository.abandonSession = { session, reason in
                abandoned.setValue((session, reason))
                return .success(())
            }
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }

        #expect(result == .success(session))
        #expect(startCount.value == 2)
        #expect(abandoned.value?.0 == staleSession)
        #expect(abandoned.value?.1 == .staleCleanup)
    }

    @Test func 남은_세션을_찾지_못하면_conflict를_돌려준다() async {
        let result = await withDependencies {
            $0.focusSessionRepository.startSession = { _ in .failure(.conflict) }
            $0.focusSessionRepository.fetchCurrentSession = { .failure(.notFound) }
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }

        #expect(result == .failure(.conflict))
    }

    @Test func 남은_세션을_정리하지_못하면_그_에러를_돌려준다() async {
        let result = await withDependencies {
            $0.focusSessionRepository.startSession = { _ in .failure(.conflict) }
            $0.focusSessionRepository.fetchCurrentSession = { [staleSession] in .success(staleSession) }
            $0.focusSessionRepository.abandonSession = { _, _ in .failure(.offline) }
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }

        #expect(result == .failure(.offline))
    }

    @Test func 다시_시작해도_막히면_한_번만_정리하고_conflict를_돌려준다() async {
        let abandonCount = LockIsolated(0)

        let result = await withDependencies {
            $0.focusSessionRepository.startSession = { _ in .failure(.conflict) }
            $0.focusSessionRepository.fetchCurrentSession = { [staleSession] in .success(staleSession) }
            $0.focusSessionRepository.abandonSession = { _, _ in
                abandonCount.withValue { $0 += 1 }
                return .success(())
            }
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }

        #expect(result == .failure(.conflict))
        #expect(abandonCount.value == 1)
    }

    @Test func 다른_에러는_정리하지_않고_그대로_돌려준다() async {
        let result = await withDependencies {
            $0.focusSessionRepository.startSession = { _ in .failure(.offline) }
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }

        #expect(result == .failure(.offline))
    }
}
