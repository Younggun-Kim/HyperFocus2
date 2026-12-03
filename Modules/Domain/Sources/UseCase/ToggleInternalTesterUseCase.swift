import Dependencies
import DependenciesMacros

/// 이 기기의 내부 테스터 표시를 뒤집는다. 바뀐 뒤 이 기기의 사용이 내부 트래픽인지 돌려준다.
@DependencyClient
public struct ToggleInternalTesterUseCase: Sendable {
    public var execute: @Sendable () async -> Result<Bool, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var toggleInternalTesterUseCase: ToggleInternalTesterUseCase {
        get { self[ToggleInternalTesterUseCase.self] }
        set { self[ToggleInternalTesterUseCase.self] = newValue }
    }
}

extension ToggleInternalTesterUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.internalTrafficRepository) var repository
            return await repository.toggleInternalTester()
        }
    )
    public static let testValue = Self()
}
