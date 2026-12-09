import CoreNetwork
import Dependencies
import Domain
import Foundation

// Domain의 포트에 live 구현을 붙인다. `DataModule.bootstrap()`이 직접 참조해 링크와 등록을 보장한다.
extension FocusSessionRepository: @retroactive DependencyKey {
    public static let liveValue = live(service: DataNetwork.service, store: PendingCompletionStore())

    /// 테스트가 가짜 `APIServiceProtocol`과 따로 만든 저장소, 정해 둔 시각을 넣을 수 있도록 인자로 받는다.
    static func live(
        service: any APIServiceProtocol,
        store: PendingCompletionStore,
        now: @escaping @Sendable () -> Date = { Date() }
    ) -> Self {
        // 기기에서 만든 세션(`isLocal`)은 도는 동안 서버에 없다. 그동안의 일은 서버를 부르지 않고 끝내고,
        // 끝낼 때 서버에 세션을 만들어 완료를 남긴다.
        let reports = FocusCompletionReportBroadcaster()
        let completions = FocusCompletionSynchronizer(service: service, store: store, now: now) {
            reports.notify($0)
        }
        return Self(
            startSession: { request, ambientSoundID in
                let request = StartSessionRequestDTO(request, ambientSound: ambientSoundID)
                return await service.request(FocusAPI.Start(request: request))
                    .domainResult("집중 세션 시작")
                    .map { $0.toEntity() }
            },
            fetchCurrentSession: {
                await service.request(FocusAPI.FetchCurrent())
                    .domainResult("진행 중인 세션 조회")
                    .map { $0.toEntity() }
            },
            abandonSession: { session, reason, ambientSoundID in
                guard !session.isLocal else { return .success(()) }
                let request = AbandonSessionRequestDTO(
                    // 서버가 마지막으로 받은 값을 그대로 보낸다. 0을 보내면 집중한 시간이 지워진다.
                    actualDurationSeconds: session.actualDurationSeconds,
                    endReason: reason.apiValue,
                    failReason: reason.failReasonAPIValue,
                    ambientSound: ambientSoundID
                )
                return await service.request(FocusAPI.Abandon(sessionID: session.id, request: request))
                    .domainResult("집중 세션 포기")
                    .map { _ in }
            },
            pauseSession: { sessionID in
                guard !FocusSession.isLocal(id: sessionID) else { return .success(()) }
                return await service.request(FocusAPI.Pause(sessionID: sessionID))
                    .domainResult("집중 세션 일시 정지")
                    .map { _ in }
            },
            resumeSession: { sessionID in
                guard !FocusSession.isLocal(id: sessionID) else { return .success(nil) }
                return await service.request(FocusAPI.Resume(sessionID: sessionID))
                    .domainResult("집중 세션 다시 시작")
                    .map { $0.toEntity() }
            },
            changeSessionTarget: { sessionID, seconds in
                guard !FocusSession.isLocal(id: sessionID) else { return .success(()) }
                let request = SessionTargetRequestDTO(targetDurationSeconds: seconds)
                return await service.request(FocusAPI.ChangeTarget(sessionID: sessionID, request: request))
                    .domainResult("집중 목표 시간 변경")
                    .map { _ in }
            },
            recordProgress: { sessionID, seconds in
                guard !FocusSession.isLocal(id: sessionID) else { return .success(()) }
                let request = SessionProgressRequestDTO(actualDurationSeconds: seconds)
                return await service.request(FocusAPI.RecordProgress(sessionID: sessionID, request: request))
                    .domainResult("집중 진행 기록")
                    .map { _ in }
            },
            completeSession: { session, completion, ambientSoundID in
                await completions.complete(session, completion, ambientSoundID: ambientSoundID)
            },
            syncPendingCompletions: { await completions.sync() },
            observeCompletionReports: { reports.stream() },
            fetchClaimableSessions: {
                await service.request(FocusAPI.FetchClaimable())
                    .domainResult("되찾을 세션 조회")
                    .map { $0.map { $0.toEntity() } }
            },
            claimSession: { sessionID in
                await service.request(FocusAPI.Claim(sessionID: sessionID))
                    .domainResult("지난 세션 되찾기")
                    .map { $0.toEntity() }
            },
            fetchMilestone: { sessionID, minute in
                guard !FocusSession.isLocal(id: sessionID) else { return .failure(.notFound) }
                return await service.request(FocusAPI.FetchMilestone(sessionID: sessionID, minute: minute))
                    .domainResult("마일스톤 조회")
                    .map { $0.toEntity() }
            }
        )
    }
}
