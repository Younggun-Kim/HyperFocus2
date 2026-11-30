import Dependencies
import Domain
import Testing

/// 추천을 받지 못해도 세션을 시작할 수 있어야 한다. 취소가 아니면 실패하지 않는지 확인한다.
struct FetchFocusSuggestionsUseCaseTests {
    private let goals = [FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500)]
    private let durations = [FocusDuration(seconds: 600, label: "10min")]

    private func execute(
        goals: Result<[FocusGoalSuggestion], DomainError>,
        history: FocusHistory = .reported(true),
        durations: Result<[FocusDuration], DomainError>
    ) async -> Result<FocusSuggestions, DomainError> {
        await withDependencies {
            $0.focusSuggestionRepository.fetchGoalSuggestions = {
                goals.map { FocusGoalSuggestions(goals: $0, history: history) }
            }
            $0.focusSuggestionRepository.fetchDurationSuggestions = { durations }
        } operation: {
            await FetchFocusSuggestionsUseCase.liveValue.execute()
        }
    }

    @Test func 받은_목표와_시간을_함께_돌려준다() async throws {
        let suggestions = try await execute(goals: .success(goals), durations: .success(durations)).get()

        #expect(suggestions == FocusSuggestions(goals: goals, durations: durations, history: .reported(true)))
    }

    @Test func 목표를_받지_못하면_목표_추천을_비운다() async throws {
        let suggestions = try await execute(goals: .failure(.offline), durations: .success(durations)).get()

        // 기록이 있는지도 알 수 없다.
        #expect(suggestions == FocusSuggestions(goals: [], durations: durations, history: nil))
    }

    @Test func 시간을_받지_못하면_기본_시간을_쓴다() async throws {
        let suggestions = try await execute(goals: .success(goals), durations: .failure(.offline)).get()

        #expect(
            suggestions
                == FocusSuggestions(
                    goals: goals,
                    durations: FocusDuration.defaults,
                    history: .reported(true),
                    durationFailure: .offline
                )
        )
    }

    @Test func 시간_목록이_비어_있으면_기본_시간을_쓴다() async throws {
        let suggestions = try await execute(goals: .success(goals), durations: .success([])).get()

        #expect(suggestions.durations == FocusDuration.defaults)
    }

    @Test func 하나라도_취소되면_cancelled를_돌려준다() async {
        let result = await execute(goals: .success(goals), durations: .failure(.cancelled))

        #expect(result == .failure(.cancelled))
    }
}
