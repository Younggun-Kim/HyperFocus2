import Dependencies
import DependenciesMacros

/// 지금까지 집중한 시간(초)을 남긴다. 앱이 끝을 보고하지 못하고 꺼져도 이 시간은 되찾을 수 있다.
@DependencyClient
public struct RecordFocusProgressUseCase: Sendable {
    public var execute: @Sendable (_ sessionID: FocusSession.ID, _ actualDurationSeconds: Int) async -> Result<Void, DomainError> = { _, _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var recordFocusProgressUseCase: RecordFocusProgressUseCase {
        get { self[RecordFocusProgressUseCase.self] }
        set { self[RecordFocusProgressUseCase.self] = newValue }
    }
}

extension RecordFocusProgressUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID, seconds in
            @Dependency(\.focusSessionRepository) var repository
            return await repository.recordProgress(sessionID, seconds)
        }
    )
    public static let testValue = Self()
}
