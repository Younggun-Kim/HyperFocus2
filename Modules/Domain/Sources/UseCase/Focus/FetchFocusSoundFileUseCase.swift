import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct FetchFocusSoundFileUseCase: Sendable {
    /// 재생할 수 있는 기기 안의 파일 위치를 돌려준다.
    public var execute: @Sendable (_ sound: FocusSound) async -> Result<URL, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var fetchFocusSoundFileUseCase: FetchFocusSoundFileUseCase {
        get { self[FetchFocusSoundFileUseCase.self] }
        set { self[FetchFocusSoundFileUseCase.self] = newValue }
    }
}

extension FetchFocusSoundFileUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sound in
            @Dependency(\.focusSoundRepository) var repository
            return await repository.fetchSoundFile(sound)
        }
    )
    public static let testValue = Self()
}
