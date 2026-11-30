import Dependencies
import DependenciesMacros

/// 집중 홈에서 고를 목표와 시간을 불러온다.
///
/// 추천을 받지 못해도 세션은 시작할 수 있어야 한다. 그래서 취소가 아니면 실패하지 않는다.
/// 목표 추천은 비우고, 시간은 `FocusDuration.defaults`로 채운다. 받지 못한 것은 `history`와 `durationFailure`에 남긴다.
@DependencyClient
public struct FetchFocusSuggestionsUseCase: Sendable {
    public var execute: @Sendable () async -> Result<FocusSuggestions, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var fetchFocusSuggestionsUseCase: FetchFocusSuggestionsUseCase {
        get { self[FetchFocusSuggestionsUseCase.self] }
        set { self[FetchFocusSuggestionsUseCase.self] = newValue }
    }
}

extension FetchFocusSuggestionsUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.focusSuggestionRepository) var repository
            async let goalsResult = repository.fetchGoalSuggestions()
            async let durationsResult = repository.fetchDurationSuggestions()
            let (goals, durations) = await (goalsResult, durationsResult)

            if goals == .failure(.cancelled) || durations == .failure(.cancelled) {
                return .failure(.cancelled)
            }
            var durationFailure: DomainError?
            if case let .failure(error) = durations {
                durationFailure = error
            }
            return .success(
                FocusSuggestions(
                    goals: (try? goals.get().goals) ?? [],
                    durations: nonEmpty(try? durations.get()) ?? FocusDuration.defaults,
                    history: try? goals.get().history,
                    durationFailure: durationFailure
                )
            )
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue

    private static func nonEmpty(_ durations: [FocusDuration]?) -> [FocusDuration]? {
        guard let durations, !durations.isEmpty else { return nil }
        return durations
    }
}
