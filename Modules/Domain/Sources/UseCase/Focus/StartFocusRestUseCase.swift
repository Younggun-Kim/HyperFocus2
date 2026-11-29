import Dependencies
import DependenciesMacros

@DependencyClient
public struct StartFocusRestUseCase: Sendable {
    public var execute: @Sendable (_ sessionID: FocusSession.ID) async -> Result<FocusRest, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var startFocusRestUseCase: StartFocusRestUseCase {
        get { self[StartFocusRestUseCase.self] }
        set { self[StartFocusRestUseCase.self] = newValue }
    }
}

extension StartFocusRestUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID in
            @Dependency(\.focusRestRepository) var repository

            let result = await repository.startRest(sessionID, FocusRest.defaultDurationSeconds)
            guard result == .failure(.conflict) else { return result }

            // 진행 중인 휴식이 있으면 그것을 이어 간다. 찾지 못하면 처음 실패(conflict)를 그대로 알린다.
            guard case let .success(current) = await repository.fetchCurrentRest() else { return result }
            return .success(current)
        }
    )
    public static let testValue = Self()
}
