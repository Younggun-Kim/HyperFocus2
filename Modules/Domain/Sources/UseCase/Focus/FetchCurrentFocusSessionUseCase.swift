import Dependencies
import DependenciesMacros

/// 진행 중인 집중 세션을 불러온다. 세션 도중 앱이 꺼졌을 때 집중 화면으로 돌아가는 데 쓴다. 없으면 실패한다.
///
/// 기기에 남은 세션 완료를 먼저 보낸다. 끝냈지만 아직 보내지 못한 세션은 진행 중으로 보이기 때문이다.
/// 보내지 못한 완료가 남으면 그 세션일 수 있으므로 세션을 돌려주지 않고 그 에러를 돌려준다.
@DependencyClient
public struct FetchCurrentFocusSessionUseCase: Sendable {
    public var execute: @Sendable () async -> Result<FocusSession, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var fetchCurrentFocusSessionUseCase: FetchCurrentFocusSessionUseCase {
        get { self[FetchCurrentFocusSessionUseCase.self] }
        set { self[FetchCurrentFocusSessionUseCase.self] = newValue }
    }
}

extension FetchCurrentFocusSessionUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.focusSessionRepository) var repository

            if case let .failure(error) = await repository.syncPendingCompletions() {
                return .failure(error)
            }
            return await repository.fetchCurrentSession()
        }
    )
    public static let testValue = Self()
}
