import Dependencies
import DependenciesMacros

/// 집중 세션 포트. 구현(`liveValue`)은 Data 모듈에 둔다.
/// Feature는 이 타입을 직접 쓰지 않고 집중 세션 UseCase를 통해서만 접근한다.
@DependencyClient
public struct FocusSessionRepository: Sendable {
    /// 시작·포기·완료의 `ambientSoundID`는 이 세션에서 쓴 배경음이다. 모르면 nil을 넘긴다.
    public var startSession:
        @Sendable (
            _ request: FocusSessionStart,
            _ ambientSoundID: FocusSound.ID?
        ) async -> Result<FocusSession, DomainError> = { _, _ in .failure(.unknown) }
    /// 진행 중인 세션. 없으면 실패한다.
    public var fetchCurrentSession: @Sendable () async -> Result<FocusSession, DomainError> = { .failure(.unknown) }
    public var abandonSession:
        @Sendable (
            _ session: FocusSession,
            _ reason: FocusSessionEndReason,
            _ ambientSoundID: FocusSound.ID?
        ) async -> Result<Void, DomainError> = { _, _, _ in .failure(.unknown) }
    public var pauseSession: @Sendable (_ sessionID: FocusSession.ID) async -> Result<Void, DomainError> = { _ in
        .failure(.unknown)
    }
    /// 다시 시작한 세션을 돌려준다. 기기에서 만든 세션은 서버에 없어 nil이다.
    public var resumeSession: @Sendable (_ sessionID: FocusSession.ID) async -> Result<FocusSession?, DomainError> = { _ in
        .failure(.unknown)
    }
    /// 하고 있는 세션의 목표 시간(초)을 바꾼다. 집중한 시간보다 짧으면 서버가 거절한다.
    public var changeSessionTarget:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ targetDurationSeconds: Int
        ) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
    /// 지금까지 집중한 시간(초)을 남긴다. 끝을 보고하지 못해도 이 값은 서버에 남는다.
    public var recordProgress:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ actualDurationSeconds: Int
        ) async -> Result<Void, DomainError> = { _, _ in .failure(.unknown) }
    /// 세션을 기록에 남기며 끝낸다. 기기에 먼저 남기고 서버에 보낸다.
    /// 서버에 닿지 못하면 `savedOnDevice`를 돌려주고, 서버가 거절했을 때만 실패한다.
    /// 기기에서 만든 세션(`isLocal`)은 서버에 세션을 먼저 만들고 끝낸다.
    public var completeSession:
        @Sendable (
            _ session: FocusSession,
            _ completion: FocusSessionCompletion,
            _ ambientSoundID: FocusSound.ID?
        ) async -> Result<FocusCompletionOutcome, DomainError> = { _, _, _ in .failure(.unknown) }
    /// 기기에 남은 세션 완료를 서버에 보낸다. 보내지 못한 것이 남으면 그 에러를 돌려준다.
    public var syncPendingCompletions: @Sendable () async -> Result<Void, DomainError> = { .failure(.unknown) }
    /// `completeSession`과 `syncPendingCompletions`가 보낸 완료마다 생긴 일을 알린다. 구독한 뒤의 것만 받는다.
    public var observeCompletionReports: @Sendable () -> AsyncStream<FocusCompletionReport> = {
        AsyncStream { $0.finish() }
    }
    /// 끝을 보고하지 못해 기록에 남지 않은 지난 세션들
    public var fetchClaimableSessions: @Sendable () async -> Result<[FocusSession], DomainError> = {
        .failure(.unknown)
    }
    /// 지난 세션의 집중 시간을 기록에 남기고, 남긴 세션을 돌려준다. 여러 번 보내도 한 번만 남는다.
    public var claimSession: @Sendable (_ sessionID: FocusSession.ID) async -> Result<FocusSession, DomainError> = { _ in
        .failure(.unknown)
    }
    /// 집중한 시간이 `minute`분에 닿았을 때 보여 줄 응원
    public var fetchMilestone:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ minute: Int
        ) async -> Result<FocusMilestone, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var focusSessionRepository: FocusSessionRepository {
        get { self[FocusSessionRepository.self] }
        set { self[FocusSessionRepository.self] = newValue }
    }
}

extension FocusSessionRepository: TestDependencyKey {
    public static let testValue = Self()
}
