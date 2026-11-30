import Dependencies
import DependenciesMacros

/// 집중 세션을 기록에 남기며 끝낸다. 서버에 닿지 못해도 기기에 남으므로 실패가 아니다.
/// 이 세션에서 쓴 배경음을 함께 알린다.
@DependencyClient
public struct CompleteFocusSessionUseCase: Sendable {
    public var execute:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ completion: FocusSessionCompletion
        ) async -> Result<FocusCompletionOutcome, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var completeFocusSessionUseCase: CompleteFocusSessionUseCase {
        get { self[CompleteFocusSessionUseCase.self] }
        set { self[CompleteFocusSessionUseCase.self] = newValue }
    }
}

extension CompleteFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID, completion in
            @Dependency(\.focusSessionRepository) var repository
            @Dependency(\.focusSoundRepository) var soundRepository
            return await repository.completeSession(sessionID, completion, soundRepository.lastUsedBackgroundID())
        }
    )
    public static let testValue = Self()
}
