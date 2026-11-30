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
    /// 기기에 남긴, 마지막으로 쓴 배경음. 쓴 적이 없으면 nil을 돌려준다.
    public var fetchLastUsedBackgroundID: @Sendable () async -> Result<FocusSound.ID?, DomainError> = {
        .failure(.unknown)
    }
    /// 집중 화면이 쓰기로 한 배경음을 기기에 남긴다. 고른 소리(`selectSound`)와 따로 남는다.
    /// 고른 적이 없어 목록의 첫 소리를 쓴 것까지 고른 소리로 남기면, 서버가 첫 소리를 바꿔도 따라가지 못한다.
    public var recordUsedBackground: @Sendable (_ sound: FocusSound) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension FocusSoundRepository {
    /// 세션 요청에 실어 보낼 배경음. 읽지 못하면 모르는 것으로 본다.
    func lastUsedBackgroundID() async -> FocusSound.ID? {
        (try? await fetchLastUsedBackgroundID().get()) ?? nil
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
