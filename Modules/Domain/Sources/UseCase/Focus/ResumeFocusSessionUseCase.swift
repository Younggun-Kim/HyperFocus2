import Dependencies
import DependenciesMacros

/// 멈춘 집중 세션을 다시 이어 간다.
@DependencyClient
public struct ResumeFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ sessionID: FocusSession.ID) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var resumeFocusSessionUseCase: ResumeFocusSessionUseCase {
        get { self[ResumeFocusSessionUseCase.self] }
        set { self[ResumeFocusSessionUseCase.self] = newValue }
    }
}

extension ResumeFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID in
            @Dependency(\.focusSessionRepository) var repository
            return await repository.resumeSession(sessionID)
        }
    )
    public static let testValue = Self()
}
