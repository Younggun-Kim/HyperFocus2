import Dependencies
import DependenciesMacros

@DependencyClient
public struct SkipFocusRestUseCase: Sendable {
    public var execute: @Sendable (_ restID: FocusRest.ID) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var skipFocusRestUseCase: SkipFocusRestUseCase {
        get { self[SkipFocusRestUseCase.self] }
        set { self[SkipFocusRestUseCase.self] = newValue }
    }
}

extension SkipFocusRestUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { restID in
            @Dependency(\.focusRestRepository) var repository
            return await repository.skipRest(restID)
        }
    )
    public static let testValue = Self()
}
