import Dependencies
import DependenciesMacros

/// 지난 세션의 집중 시간을 기록에 남기고, 남긴 세션을 돌려준다.
@DependencyClient
public struct ClaimFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ sessionID: FocusSession.ID) async -> Result<FocusSession, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var claimFocusSessionUseCase: ClaimFocusSessionUseCase {
        get { self[ClaimFocusSessionUseCase.self] }
        set { self[ClaimFocusSessionUseCase.self] = newValue }
    }
}

extension ClaimFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID in
            @Dependency(\.focusSessionRepository) var repository
            return await repository.claimSession(sessionID)
        }
    )
    public static let testValue = Self()
}
