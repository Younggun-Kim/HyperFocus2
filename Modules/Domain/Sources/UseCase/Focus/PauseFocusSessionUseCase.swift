import Dependencies
import DependenciesMacros

/// 집중 세션을 잠시 멈춘다.
@DependencyClient
public struct PauseFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ sessionID: FocusSession.ID) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var pauseFocusSessionUseCase: PauseFocusSessionUseCase {
        get { self[PauseFocusSessionUseCase.self] }
        set { self[PauseFocusSessionUseCase.self] = newValue }
    }
}

extension PauseFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID in
            @Dependency(\.focusSessionRepository) var repository
            return await repository.pauseSession(sessionID)
        }
    )
    public static let testValue = Self()
}
