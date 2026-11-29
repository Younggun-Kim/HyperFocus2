import Dependencies
import DependenciesMacros

@DependencyClient
public struct ExtendFocusRestUseCase: Sendable {
    public var execute: @Sendable (_ restID: FocusRest.ID) async -> Result<FocusRestExtension, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var extendFocusRestUseCase: ExtendFocusRestUseCase {
        get { self[ExtendFocusRestUseCase.self] }
        set { self[ExtendFocusRestUseCase.self] = newValue }
    }
}

extension ExtendFocusRestUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { restID in
            @Dependency(\.focusRestRepository) var repository
            return await repository.extendRest(restID)
        }
    )
    public static let testValue = Self()
}
