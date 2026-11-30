import Dependencies
import DependenciesMacros

/// 집중 세션을 시작한다.
///
/// 끝을 보고하지 못한 세션이 서버에 진행 중으로 남아 있으면 새 세션이 `conflict`로 막힌다.
/// 그때는 남은 세션을 앱이 정리했다고 알리고(사용자의 포기로 세지 않는다) 한 번 더 시작한다.
///
/// 서버에 닿지 못하면 기기에서 세션을 만들어 타이머는 돌게 한다. 이 세션은 기록에 남지 않는다.
///
/// 마지막으로 쓴 배경음을 함께 알린다. 설치하고 처음 시작할 때는 아직 쓴 배경음이 없어 비어 간다.
@DependencyClient
public struct StartFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ request: FocusSessionStart) async -> Result<FocusSession, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var startFocusSessionUseCase: StartFocusSessionUseCase {
        get { self[StartFocusSessionUseCase.self] }
        set { self[StartFocusSessionUseCase.self] = newValue }
    }
}

extension StartFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { request in
            @Dependency(\.focusSessionRepository) var repository
            @Dependency(\.focusSoundRepository) var soundRepository
            @Dependency(\.uuid) var uuid
            @Dependency(\.date.now) var now

            let ambientSoundID = await soundRepository.lastUsedBackgroundID()
            let start: @Sendable () async -> Result<FocusSession, DomainError> = {
                let result = await repository.startSession(request, ambientSoundID)
                guard case let .failure(error) = result, error.isServerUnreachable else { return result }
                return .success(.local(request, uuid: uuid(), startedAt: now))
            }

            let result = await start()
            guard result == .failure(.conflict) else { return result }

            // 남은 세션을 찾지 못하면 처음 실패(conflict)를 그대로 알린다.
            guard case let .success(staleSession) = await repository.fetchCurrentSession() else { return result }
            // 남은 세션이 어떤 배경음을 썼는지는 알 수 없어 비워 보낸다.
            if case let .failure(error) = await repository.abandonSession(staleSession, .staleCleanup, nil) {
                return .failure(error)
            }
            return await start()
        }
    )
    public static let testValue = Self()
}
