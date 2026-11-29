import Dependencies
import DependenciesMacros

@DependencyClient
public struct FetchFocusSoundsUseCase: Sendable {
    public var execute: @Sendable () async -> Result<FocusSounds, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var fetchFocusSoundsUseCase: FetchFocusSoundsUseCase {
        get { self[FetchFocusSoundsUseCase.self] }
        set { self[FetchFocusSoundsUseCase.self] = newValue }
    }
}

extension FetchFocusSoundsUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.focusSoundRepository) var repository

            async let catalog = repository.fetchSounds()
            async let selection = repository.fetchSoundSelection()
            // 고른 소리를 읽지 못해도 목록은 쓸 수 있다. 고른 적이 없는 것으로 본다.
            let resolvedSelection = (try? await selection.get()) ?? FocusSoundSelection()
            return await catalog.map { FocusSounds(catalog: $0, selection: resolvedSelection) }
        }
    )
    public static let testValue = Self()
}
