import Dependencies
import DependenciesMacros

/// 하고 있는 집중 세션의 목표 시간을 바꾼다.
@DependencyClient
public struct ChangeFocusTargetUseCase: Sendable {
    public var execute:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ targetDurationSeconds: Int
        ) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var changeFocusTargetUseCase: ChangeFocusTargetUseCase {
        get { self[ChangeFocusTargetUseCase.self] }
        set { self[ChangeFocusTargetUseCase.self] = newValue }
    }
}

extension ChangeFocusTargetUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID, targetDurationSeconds in
            @Dependency(\.focusSessionRepository) var repository
            return await repository.changeSessionTarget(sessionID, targetDurationSeconds)
        }
    )
    public static let testValue = Self()
}
