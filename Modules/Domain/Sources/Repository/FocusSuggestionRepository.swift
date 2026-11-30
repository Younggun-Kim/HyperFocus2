import Dependencies
import DependenciesMacros

/// 집중 홈의 추천 포트. 구현(`liveValue`)은 Data 모듈에 둔다.
/// Feature는 이 타입을 직접 쓰지 않고 `FetchFocusSuggestionsUseCase`를 통해서만 접근한다.
@DependencyClient
public struct FocusSuggestionRepository: Sendable {
    public var fetchGoalSuggestions: @Sendable () async -> Result<FocusGoalSuggestions, DomainError> = {
        .failure(.unknown)
    }
    public var fetchDurationSuggestions: @Sendable () async -> Result<[FocusDuration], DomainError> = {
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var focusSuggestionRepository: FocusSuggestionRepository {
        get { self[FocusSuggestionRepository.self] }
        set { self[FocusSuggestionRepository.self] = newValue }
    }
}

extension FocusSuggestionRepository: TestDependencyKey {
    public static let testValue = Self()
    public static let previewValue = Self(
        fetchGoalSuggestions: { .success(FocusGoalSuggestions(goals: [], history: .reported(false))) },
        fetchDurationSuggestions: { .success(FocusDuration.defaults) }
    )
}
