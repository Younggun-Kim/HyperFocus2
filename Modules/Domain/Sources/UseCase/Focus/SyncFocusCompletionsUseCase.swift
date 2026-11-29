import Dependencies
import DependenciesMacros

/// 서버에 보내지 못하고 기기에 남은 세션 완료를 다시 보낸다. 남은 것이 있으면 실패를 돌려준다.
@DependencyClient
public struct SyncFocusCompletionsUseCase: Sendable {
    public var execute: @Sendable () async -> Result<Void, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var syncFocusCompletionsUseCase: SyncFocusCompletionsUseCase {
        get { self[SyncFocusCompletionsUseCase.self] }
        set { self[SyncFocusCompletionsUseCase.self] = newValue }
    }
}

extension SyncFocusCompletionsUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.focusSessionRepository) var repository
            return await repository.syncPendingCompletions()
        }
    )
    public static let testValue = Self()
}
