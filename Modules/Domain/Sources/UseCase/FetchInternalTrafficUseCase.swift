import Dependencies
import DependenciesMacros

/// 이 기기의 사용이 내부 트래픽인지 답한다.
@DependencyClient
public struct FetchInternalTrafficUseCase: Sendable {
    public var execute: @Sendable () async -> Result<Bool, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var fetchInternalTrafficUseCase: FetchInternalTrafficUseCase {
        get { self[FetchInternalTrafficUseCase.self] }
        set { self[FetchInternalTrafficUseCase.self] = newValue }
    }
}

extension FetchInternalTrafficUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.internalTrafficRepository) var repository
            return .success(repository.isInternalTraffic())
        }
    )
    public static let testValue = Self()
}
