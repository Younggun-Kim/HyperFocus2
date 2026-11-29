import CoreNetwork
import Dependencies
import Domain

// Domain의 포트에 live 구현을 붙인다. `DataModule.bootstrap()`이 직접 참조해 링크와 등록을 보장한다.
extension FocusSessionRepository: @retroactive DependencyKey {
    public static let liveValue = live(service: DataNetwork.service)

    /// 테스트가 가짜 `APIServiceProtocol`을 넣을 수 있도록 통신 객체를 인자로 받는다.
    static func live(service: any APIServiceProtocol) -> Self {
        Self(
            startSession: { request in
                await service.request(FocusAPI.Start(request: StartSessionRequestDTO(request)))
                    .domainResult("집중 세션 시작")
                    .map { $0.toEntity() }
            },
            fetchCurrentSession: {
                await service.request(FocusAPI.FetchCurrent())
                    .domainResult("진행 중인 세션 조회")
                    .map { $0.toEntity() }
            },
            abandonSession: { session, reason in
                let request = AbandonSessionRequestDTO(
                    // 서버가 마지막으로 받은 값을 그대로 보낸다. 0을 보내면 집중한 시간이 지워진다.
                    actualDurationSeconds: session.actualDurationSeconds,
                    endReason: reason.apiValue
                )
                return await service.request(FocusAPI.Abandon(sessionID: session.id, request: request))
                    .domainResult("집중 세션 포기")
                    .map { _ in }
            },
            fetchClaimableSessions: {
                await service.request(FocusAPI.FetchClaimable())
                    .domainResult("되찾을 세션 조회")
                    .map { $0.map { $0.toEntity() } }
            },
            claimSession: { sessionID in
                await service.request(FocusAPI.Claim(sessionID: sessionID))
                    .domainResult("지난 세션 되찾기")
                    .map { _ in }
            }
        )
    }
}
