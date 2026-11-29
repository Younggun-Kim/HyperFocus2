import Dependencies
import Domain
import Testing

struct FocusMilestoneTests {
    @Test(arguments: [
        (59, nil),
        (60, 1),
        (119, 1),
        (120, nil),
        (180, 3),
        (300, 5),
        (1500, 25),
        (3600, 60),
        (3660, nil),
    ])
    func 정해_둔_분에_닿아_있을_때만_그_분을_돌려준다(elapsedSeconds: Int, expected: Int?) {
        #expect(FocusMilestone.minute(reachedAt: elapsedSeconds) == expected)
    }

    @Test func 응원_조회는_세션_ID와_분을_저장소에_넘긴다() async throws {
        let received = LockIsolated<(String, Int)?>(nil)
        let milestone = FocusMilestone(id: "5m", minute: 5, message: "Engine's warming up!")

        let result = try await withDependencies {
            $0.focusSessionRepository.fetchMilestone = { id, minute in
                received.setValue((id, minute))
                return .success(milestone)
            }
        } operation: {
            try await FetchFocusMilestoneUseCase.liveValue.execute("session-1", 5).get()
        }

        #expect(result == milestone)
        #expect(received.value?.0 == "session-1")
        #expect(received.value?.1 == 5)
    }
}
