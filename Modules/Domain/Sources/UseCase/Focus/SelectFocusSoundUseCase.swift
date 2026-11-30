import Dependencies
import DependenciesMacros

@DependencyClient
public struct SelectFocusSoundUseCase: Sendable {
    /// 고른 소리를 남겨 다음 세션에서도 쓴다.
    public var execute: @Sendable (_ sound: FocusSound) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var selectFocusSoundUseCase: SelectFocusSoundUseCase {
        get { self[SelectFocusSoundUseCase.self] }
        set { self[SelectFocusSoundUseCase.self] = newValue }
    }
}

extension SelectFocusSoundUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sound in
            @Dependency(\.focusSoundRepository) var repository
            let result = await repository.selectSound(sound)
            // 고른 배경음은 곧바로 쓰는 배경음이다. 남기지 못해도 고르기는 끝났다.
            if case .success = result, sound.kind == .background {
                _ = await repository.recordUsedBackground(sound)
            }
            return result
        }
    )
    public static let testValue = Self()
}
