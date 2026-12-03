import Dependencies
import DependenciesMacros

/// 이 기기의 사용을 실사용자 지표에서 뺄지 정한다.
@DependencyClient
public struct InternalTrafficRepository: Sendable {
    /// 개발 빌드이거나 이 기기를 내부 테스터로 표시했으면 true다.
    public var isInternalTraffic: @Sendable () -> Bool = { false }
    /// 이 기기의 내부 테스터 표시를 뒤집고, 바뀐 뒤의 `isInternalTraffic` 값을 돌려준다.
    public var toggleInternalTester: @Sendable () async -> Result<Bool, DomainError> = { .failure(.unknown) }
}

extension DependencyValues {
    public var internalTrafficRepository: InternalTrafficRepository {
        get { self[InternalTrafficRepository.self] }
        set { self[InternalTrafficRepository.self] = newValue }
    }
}

extension InternalTrafficRepository: TestDependencyKey {
    public static let testValue = Self()
}
