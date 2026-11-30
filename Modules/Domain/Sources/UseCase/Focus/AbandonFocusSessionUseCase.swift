import Dependencies
import DependenciesMacros

/// 사용자가 집중 세션을 그만둔다. 세션의 `actualDurationSeconds`에 그때까지 집중한 시간을 담아 보낸다.
/// 이 세션에서 쓴 배경음을 함께 알린다.
@DependencyClient
public struct AbandonFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ session: FocusSession, _ reason: FocusAbandonReason) async -> Result<Void, DomainError> = { _, _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var abandonFocusSessionUseCase: AbandonFocusSessionUseCase {
        get { self[AbandonFocusSessionUseCase.self] }
        set { self[AbandonFocusSessionUseCase.self] = newValue }
    }
}

extension AbandonFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { session, reason in
            @Dependency(\.focusSessionRepository) var repository
            @Dependency(\.focusSoundRepository) var soundRepository
            return await repository.abandonSession(
                session,
                .userAbandoned(reason),
                soundRepository.lastUsedBackgroundID()
            )
        }
    )
    public static let testValue = Self()
}
