import Dependencies
import DependenciesMacros

/// 푸시 알림을 받을 기기 토큰 포트. 구현(`liveValue`)은 Data 모듈에 둔다.
/// 토큰은 기기의 것이고, 서버에는 지금 로그인된 계정의 것으로 등록된다.
@DependencyClient
public struct PushTokenRepository: Sendable {
    /// 시스템이 준 토큰을 기기에 남기고 서버에 등록한다. 서버에 닿지 못해도 기기에는 남는다.
    public var registerPushToken: @Sendable (_ token: String) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
    /// 기기에 남은 토큰을 지금 계정의 것으로 다시 등록한다. 남은 토큰이 없으면 아무 일도 하지 않는다.
    public var syncPushToken: @Sendable () async -> Result<Void, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var pushTokenRepository: PushTokenRepository {
        get { self[PushTokenRepository.self] }
        set { self[PushTokenRepository.self] = newValue }
    }
}

extension PushTokenRepository: TestDependencyKey {
    public static let testValue = Self()
    public static let previewValue = Self(
        registerPushToken: { _ in .success(()) },
        syncPushToken: { .success(()) }
    )
}
