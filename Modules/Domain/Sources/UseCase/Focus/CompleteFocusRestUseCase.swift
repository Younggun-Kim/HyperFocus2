import Dependencies
import DependenciesMacros

@DependencyClient
public struct CompleteFocusRestUseCase: Sendable {
    public var execute:
        @Sendable (
            _ restID: FocusRest.ID,
            _ actualDurationSeconds: Int
        ) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var completeFocusRestUseCase: CompleteFocusRestUseCase {
        get { self[CompleteFocusRestUseCase.self] }
        set { self[CompleteFocusRestUseCase.self] = newValue }
    }
}

extension CompleteFocusRestUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { restID, seconds in
            @Dependency(\.focusRestRepository) var repository
            return await repository.completeRest(restID, seconds)
        }
    )
    public static let testValue = Self()
}
