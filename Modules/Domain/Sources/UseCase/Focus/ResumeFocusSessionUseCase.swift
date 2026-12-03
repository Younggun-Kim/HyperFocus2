import Dependencies
import DependenciesMacros

/// 멈춘 집중 세션을 다시 이어 가고, 다시 시작한 세션을 돌려준다. 기기에서 만든 세션은 서버에 없어 nil이다.
@DependencyClient
public struct ResumeFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ sessionID: FocusSession.ID) async -> Result<FocusSession?, DomainError> = { _ in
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
