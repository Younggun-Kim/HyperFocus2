import CoreNetwork
import Dependencies
import Domain

extension FocusRestRepository: @retroactive DependencyKey {
    public static let liveValue = live(service: DataNetwork.service)

    /// 테스트가 가짜 `APIServiceProtocol`을 넣을 수 있도록 통신 객체를 인자로 받는다.
    static func live(service: any APIServiceProtocol) -> Self {
        Self(
            startRest: { sessionID, targetDurationSeconds in
                let request = StartRestRequestDTO(
                    focusSessionId: sessionID,
                    targetDurationSeconds: targetDurationSeconds
                )
                return await service.request(RestAPI.Start(request: request))
                    .domainResult("휴식 시작")
                    .map { $0.toEntity() }
            },
            fetchCurrentRest: {
                await service.request(RestAPI.FetchCurrent())
                    .domainResult("진행 중인 휴식 조회")
                    .map { $0.toEntity() }
            },
            skipRest: { restID in
                await service.request(RestAPI.Skip(restID: restID))
                    .domainResult("휴식 건너뛰기")
                    .map { _ in }
            },
            completeRest: { restID, seconds in
                let request = CompleteRestRequestDTO(actualDurationSeconds: seconds)
                return await service.request(RestAPI.Complete(restID: restID, request: request))
                    .domainResult("휴식 끝내기")
                    .map { _ in }
            },
            extendRest: { restID in
                await service.request(RestAPI.Extend(restID: restID))
                    .domainResult("휴식 연장")
                    .map { $0.toEntity() }
            }
        )
    }
}
