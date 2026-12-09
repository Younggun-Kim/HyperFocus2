import Dependencies
import Domain
import Foundation
import Testing

/// 멈춤, 다시 시작, 진행 기록, 목표 시간 변경 UseCase는 지금 Repository에 위임만 한다. 위임이 끊기지 않았는지 확인한다.
struct FocusSessionProgressUseCaseTests {
    @Test func 멈춤은_세션_ID를_저장소에_넘긴다() async throws {
        let received = LockIsolated<String?>(nil)

        try await withDependencies {
            $0.focusSessionRepository.pauseSession = { id in
                received.setValue(id)
                return .success(())
            }
        } operation: {
            try await PauseFocusSessionUseCase.liveValue.execute("session-1").get()
        }

        #expect(received.value == "session-1")
    }

    @Test func 다시_시작은_세션_ID를_저장소에_넘기고_다시_시작한_세션을_돌려준다() async throws {
        let received = LockIsolated<String?>(nil)
        let resumed = FocusSession(id: "session-1", actualDurationSeconds: 120, startedAt: Date(timeIntervalSince1970: 0))

        let session = try await withDependencies {
            $0.focusSessionRepository.resumeSession = { id in
                received.setValue(id)
                return .success(resumed)
            }
        } operation: {
            try await ResumeFocusSessionUseCase.liveValue.execute("session-1").get()
        }

        #expect(received.value == "session-1")
        #expect(session == resumed)
    }

    @Test func 진행_기록은_세션_ID와_집중한_시간을_저장소에_넘긴다() async throws {
        let received = LockIsolated<(String, Int)?>(nil)

        try await withDependencies {
            $0.focusSessionRepository.recordProgress = { id, seconds in
                received.setValue((id, seconds))
                return .success(())
            }
        } operation: {
            try await RecordFocusProgressUseCase.liveValue.execute("session-1", 95).get()
        }

        #expect(received.value?.0 == "session-1")
        #expect(received.value?.1 == 95)
    }

    @Test func 목표_시간_변경은_세션_ID와_새_목표_시간을_저장소에_넘긴다() async throws {
        let received = LockIsolated<(String, Int)?>(nil)

        try await withDependencies {
            $0.focusSessionRepository.changeSessionTarget = { id, seconds in
                received.setValue((id, seconds))
                return .success(())
            }
        } operation: {
            try await ChangeFocusTargetUseCase.liveValue.execute("session-1", 3600).get()
        }

        #expect(received.value?.0 == "session-1")
        #expect(received.value?.1 == 3600)
    }

    @Test func 새_목표_시간은_집중한_시간에_여유를_더한_것부터_고를_수_있다() {
        #expect(FocusSession.minimumTargetSeconds(elapsedSeconds: 0) == 30)
        #expect(FocusSession.minimumTargetSeconds(elapsedSeconds: 600) == 630)
    }

    @Test func 저장소의_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.offline) {
            try await withDependencies {
                $0.focusSessionRepository.pauseSession = { _ in .failure(.offline) }
            } operation: {
                try await PauseFocusSessionUseCase.liveValue.execute("session-1").get()
            }
        }
    }
}
