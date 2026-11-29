import Dependencies
import DependenciesMacros

/// 집중 세션 포트. 구현(`liveValue`)은 Data 모듈에 둔다.
/// Feature는 이 타입을 직접 쓰지 않고 집중 세션 UseCase를 통해서만 접근한다.
@DependencyClient
public struct FocusSessionRepository: Sendable {
    public var startSession: @Sendable (_ request: FocusSessionStart) async -> Result<FocusSession, DomainError> = {
        _ in .failure(.unknown)
    }
    /// 진행 중인 세션. 없으면 실패한다.
    public var fetchCurrentSession: @Sendable () async -> Result<FocusSession, DomainError> = { .failure(.unknown) }
    public var abandonSession:
        @Sendable (
            _ session: FocusSession,
            _ reason: FocusSessionEndReason
        ) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
    /// 끝을 보고하지 못해 기록에 남지 않은 지난 세션들
    public var fetchClaimableSessions: @Sendable () async -> Result<[FocusSession], DomainError> = {
        .failure(.unknown)
    }
    /// 지난 세션의 집중 시간을 기록에 남긴다. 여러 번 보내도 한 번만 남는다.
    public var claimSession: @Sendable (_ sessionID: FocusSession.ID) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var focusSessionRepository: FocusSessionRepository {
        get { self[FocusSessionRepository.self] }
        set { self[FocusSessionRepository.self] = newValue }
    }
}

extension FocusSessionRepository: TestDependencyKey {
    public static let testValue = Self()
}
