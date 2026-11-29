import Dependencies
import DependenciesMacros

/// 끝을 보고하지 못해 기록에 남지 않은 지난 세션을 불러온다. 되찾을지 사용자에게 묻는 데 쓴다.
@DependencyClient
public struct FetchClaimableSessionsUseCase: Sendable {
    public var execute: @Sendable () async -> Result<[FocusSession], DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var fetchClaimableSessionsUseCase: FetchClaimableSessionsUseCase {
        get { self[FetchClaimableSessionsUseCase.self] }
        set { self[FetchClaimableSessionsUseCase.self] = newValue }
    }
}

extension FetchClaimableSessionsUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.focusSessionRepository) var repository
            return await repository.fetchClaimableSessions()
        }
    )
    public static let testValue = Self()
}
