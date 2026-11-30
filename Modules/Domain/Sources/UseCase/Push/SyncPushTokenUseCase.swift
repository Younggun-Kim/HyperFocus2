import Dependencies
import DependenciesMacros

/// 기기에 남은 푸시 토큰을 지금 계정의 것으로 다시 등록한다.
///
/// 언제 맞출지(계정이 정해졌을 때)는 App의 `RootFeature`가 정한다. 계정이 바뀌면 알림도 새 계정으로 가야 한다.
@DependencyClient
public struct SyncPushTokenUseCase: Sendable {
    public var execute: @Sendable () async -> Result<Void, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var syncPushTokenUseCase: SyncPushTokenUseCase {
        get { self[SyncPushTokenUseCase.self] }
        set { self[SyncPushTokenUseCase.self] = newValue }
    }
}

extension SyncPushTokenUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.pushTokenRepository) var repository
            return await repository.syncPushToken()
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
