import Dependencies
import DependenciesMacros

/// 집중 세션을 시작한다.
///
/// 끝을 보고하지 못한 세션이 서버에 진행 중으로 남아 있으면 새 세션이 `conflict`로 막힌다.
/// 그때는 남은 세션을 앱이 정리했다고 알리고(사용자의 포기로 세지 않는다) 한 번 더 시작한다.
/// 서버가 정리를 거절했거나 정리하고도 다시 막히면, 서버에 있는 세션을 이어받아 그 세션으로 시작한다.
///
/// 서버에 닿지 못하면 기기에서 세션을 만들어 타이머는 돌게 한다. 이 세션은 끝낼 때 서버에 올린다.
///
/// 마지막으로 쓴 배경음을 함께 알린다. 설치하고 처음 시작할 때는 아직 쓴 배경음이 없어 비어 간다.
/// 남은 세션을 정리했으면 결과에 함께 담는다.
@DependencyClient
public struct StartFocusSessionUseCase: Sendable {
    public var execute: @Sendable (_ request: FocusSessionStart) async -> Result<StartedFocusSession, DomainError> = {
        _ in .failure(.unknown)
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
            let startOnDevice: @Sendable () -> FocusSession = {
                .local(request, uuid: uuid(), startedAt: now)
            }
            let start: @Sendable () async -> Result<FocusSession, DomainError> = {
                let result = await repository.startSession(request, ambientSoundID)
                guard case let .failure(error) = result, error.isServerUnreachable else { return result }
                return .success(startOnDevice())
            }
            // 이어받은 세션은 멈춘 채 남아 있었을 수 있다. 타이머가 다시 도니 서버에도 알린다. 알리지 못해도 시작은 한다.
            let takeOver: @Sendable (FocusSession) async -> Result<FocusSession, DomainError> = { session in
                _ = await repository.resumeSession(session.id)
                return .success(session)
            }

            let started = { (session: FocusSession) in StartedFocusSession(session: session) }
            let result = await start()
            guard result == .failure(.conflict) else { return result.map(started) }

            // 남은 세션을 찾지 못하면 처음 실패(conflict)를 그대로 알린다.
            guard case let .success(staleSession) = await repository.fetchCurrentSession() else { return result.map(started) }
            // 남은 세션이 어떤 배경음을 썼는지는 알 수 없어 비워 보낸다.
            if case let .failure(error) = await repository.abandonSession(staleSession, .staleCleanup, nil) {
                guard !error.isServerUnreachable else { return .success(started(startOnDevice())) }
                guard error != .cancelled else { return .failure(error) }
                return await takeOver(staleSession).map(started)
            }

            let cleanedUp = { (session: FocusSession) in
                StartedFocusSession(session: session, cleanedUpSession: staleSession)
            }
            let retry = await start()
            guard retry == .failure(.conflict) else { return retry.map(cleanedUp) }
            // 정리했는데도 막혔다. 그사이 다른 세션이 시작됐다.
            guard case let .success(running) = await repository.fetchCurrentSession() else { return retry.map(cleanedUp) }
            return await takeOver(running).map(cleanedUp)
        }
    )
    public static let testValue = Self()
}
