import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct FocusSoundRepository: Sendable {
    public var fetchSounds: @Sendable () async -> Result<FocusSoundCatalog, DomainError> = { .failure(.unknown) }
    /// 소리 파일을 기기에 받아 그 위치를 돌려준다. 이미 받은 파일이면 다시 받지 않는다.
    public var fetchSoundFile: @Sendable (_ sound: FocusSound) async -> Result<URL, DomainError> = { _ in
        .failure(.unknown)
    }
    /// 기기에 남긴, 마지막으로 고른 소리. 고른 적이 없으면 빈 값을 돌려준다.
    public var fetchSoundSelection: @Sendable () async -> Result<FocusSoundSelection, DomainError> = {
        .failure(.unknown)
    }
    /// 고른 소리를 기기에 남긴다. 배경음과 알람은 따로 남는다.
    public var selectSound: @Sendable (_ sound: FocusSound) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var focusSoundRepository: FocusSoundRepository {
        get { self[FocusSoundRepository.self] }
        set { self[FocusSoundRepository.self] = newValue }
    }
}

extension FocusSoundRepository: TestDependencyKey {
    public static let testValue = Self()
}
