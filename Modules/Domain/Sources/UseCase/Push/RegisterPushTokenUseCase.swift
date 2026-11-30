import Dependencies
import DependenciesMacros

/// 시스템이 준 푸시 토큰을 서버에 등록한다. 앱을 켤 때마다 시스템이 토큰을 다시 준다.
///
/// 로그인 전이라 등록하지 못해도 토큰은 기기에 남는다. 계정이 정해지면 `SyncPushTokenUseCase`가 등록한다.
@DependencyClient
public struct RegisterPushTokenUseCase: Sendable {
    public var execute: @Sendable (_ token: String) async -> Result<Void, DomainError> = { _ in .failure(.unknown) }
}

extension DependencyValues {
    public var registerPushTokenUseCase: RegisterPushTokenUseCase {
        get { self[RegisterPushTokenUseCase.self] }
        set { self[RegisterPushTokenUseCase.self] = newValue }
    }
}

extension RegisterPushTokenUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { token in
            @Dependency(\.pushTokenRepository) var repository
            return await repository.registerPushToken(token)
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
