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
            let sounds = await catalog.map { FocusSounds(catalog: $0, selection: resolvedSelection) }
            // 세션을 시작·완료·포기할 때 이 배경음을 서버에 알린다. 남기지 못해도 소리는 쓸 수 있다.
            if case let .success(sounds) = sounds, let background = sounds.selectedBackground {
                _ = await repository.recordUsedBackground(background)
            }
            return sounds
        }
    )
    public static let testValue = Self()
}
