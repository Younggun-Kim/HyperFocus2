import Dependencies
import DependenciesMacros

@DependencyClient
public struct FocusRestRepository: Sendable {
    /// 끝낸 집중 세션에 이어 휴식을 시작한다. 진행 중인 휴식이 있으면 `conflict`로 실패한다.
    public var startRest:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ targetDurationSeconds: Int
        ) async -> Result<FocusRest, DomainError> = { _, _ in .failure(.unknown) }
    /// 진행 중인 휴식. 없으면 실패한다.
    public var fetchCurrentRest: @Sendable () async -> Result<FocusRest, DomainError> = { .failure(.unknown) }
    public var skipRest: @Sendable (_ restID: FocusRest.ID) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
    public var completeRest:
        @Sendable (
            _ restID: FocusRest.ID,
            _ actualDurationSeconds: Int
        ) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
    public var extendRest: @Sendable (_ restID: FocusRest.ID) async -> Result<FocusRestExtension, DomainError> = { _ in
        .failure(.unknown)
    }
}

extension DependencyValues {
    public var focusRestRepository: FocusRestRepository {
        get { self[FocusRestRepository.self] }
        set { self[FocusRestRepository.self] = newValue }
    }
}

extension FocusRestRepository: TestDependencyKey {
    public static let testValue = Self()
}
