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

    /// 마지막으로 쓴 배경음을 정해 두고 시작한다.
    private func start(
        lastUsedBackgroundID: Result<FocusSound.ID?, DomainError> = .success(nil),
        _ updateValues: (inout DependencyValues) -> Void
    ) async -> Result<FocusSession, DomainError> {
        await withDependencies {
            $0.focusSoundRepository.fetchLastUsedBackgroundID = { lastUsedBackgroundID }
            updateValues(&$0)
        } operation: {
            await StartFocusSessionUseCase.liveValue.execute(request)
        }
    }

    @Test func 시작한_세션을_돌려준다() async {
        let result = await start {
            $0.focusSessionRepository.startSession = { [session] _, _ in .success(session) }
        }

        #expect(result == .success(session))
    }

    @Test func 마지막으로_쓴_배경음을_함께_넘긴다() async {
        let received = LockIsolated<[FocusSound.ID?]>([])

        _ = await start(lastUsedBackgroundID: .success("rain")) {
            $0.focusSessionRepository.startSession = { [session] _, ambientSoundID in
                received.withValue { $0.append(ambientSoundID) }
                return .success(session)
            }
        }

        #expect(received.value == ["rain"])
    }

    @Test func 쓴_배경음을_읽지_못해도_비워서_시작한다() async {
        let received = LockIsolated<[FocusSound.ID?]>([])

        let result = await start(lastUsedBackgroundID: .failure(.unknown)) {
            $0.focusSessionRepository.startSession = { [session] _, ambientSoundID in
                received.withValue { $0.append(ambientSoundID) }
                return .success(session)
            }
        }

        #expect(result == .success(session))
        #expect(received.value == [nil])
    }

    @Test func 남은_세션에_막히면_정리하고_다시_시작한다() async {
        let startedWith = LockIsolated<[FocusSound.ID?]>([])
        let abandoned = LockIsolated<(FocusSession, FocusSessionEndReason, FocusSound.ID?)?>(nil)

        let result = await start(lastUsedBackgroundID: .success("rain")) {
            $0.focusSessionRepository.startSession = { [session] _, ambientSoundID in
                startedWith.withValue { $0.append(ambientSoundID) }
                return startedWith.value.count == 1 ? .failure(.conflict) : .success(session)
            }
            $0.focusSessionRepository.fetchCurrentSession = { [staleSession] in .success(staleSession) }
            $0.focusSessionRepository.abandonSession = { session, reason, ambientSoundID in
                abandoned.setValue((session, reason, ambientSoundID))
                return .success(())
            }
        }

        #expect(result == .success(session))
        #expect(startedWith.value == ["rain", "rain"])
        #expect(abandoned.value?.0 == staleSession)
        #expect(abandoned.value?.1 == .staleCleanup)
        // 남은 세션이 쓴 배경음은 알 수 없다.
        #expect(abandoned.value?.2 == .some(nil))
    }

    @Test func 남은_세션을_찾지_못하면_conflict를_돌려준다() async {
        let result = await start {
            $0.focusSessionRepository.startSession = { _, _ in .failure(.conflict) }
            $0.focusSessionRepository.fetchCurrentSession = { .failure(.notFound) }
        }

        #expect(result == .failure(.conflict))
    }

    @Test func 남은_세션을_정리하지_못하면_그_에러를_돌려준다() async {
        let result = await start {
            $0.focusSessionRepository.startSession = { _, _ in .failure(.conflict) }
            $0.focusSessionRepository.fetchCurrentSession = { [staleSession] in .success(staleSession) }
            $0.focusSessionRepository.abandonSession = { _, _, _ in .failure(.offline) }
        }

        #expect(result == .failure(.offline))
    }

    @Test func 다시_시작해도_막히면_한_번만_정리하고_conflict를_돌려준다() async {
        let abandonCount = LockIsolated(0)

        let result = await start {
            $0.focusSessionRepository.startSession = { _, _ in .failure(.conflict) }
            $0.focusSessionRepository.fetchCurrentSession = { [staleSession] in .success(staleSession) }
            $0.focusSessionRepository.abandonSession = { _, _, _ in
                abandonCount.withValue { $0 += 1 }
                return .success(())
            }
        }

        #expect(result == .failure(.conflict))
        #expect(abandonCount.value == 1)
    }

    @Test func 다른_에러는_정리하지_않고_그대로_돌려준다() async {
        let result = await start {
            $0.focusSessionRepository.startSession = { _, _ in .failure(.offline) }
        }

        #expect(result == .failure(.offline))
    }
}
