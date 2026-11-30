import CoreNetwork
import Dependencies
import Domain

// Domain의 포트에 live 구현을 붙인다. `DataModule.bootstrap()`이 직접 참조해 링크와 등록을 보장한다.
extension SurveyRepository: @retroactive DependencyKey {
    public static let liveValue = live(service: DataNetwork.service, device: { .current })

    /// - Parameter device: 보낼 때마다 읽는다(앱 업데이트 후에도 최신 값).
    static func live(
        service: any APIServiceProtocol,
        device: @escaping @Sendable () -> DeviceInfo
    ) -> Self {
        Self(
            fetchSurveyPrompt: {
                await service.request(SurveyAPI.FetchPmfEligibility())
                    .domainResult("설문 대상 조회")
                    .map { $0.toEntity() }
            },
            submitPmfSurvey: { answer, comment in
                let topic = answer.followUpTopic
                let request = PmfSurveyRequestDTO(
                    disappointment: answer.apiValue,
                    mainBenefit: topic == .mainBenefit ? comment : nil,
                    improvement: topic == .improvement ? comment : nil,
                    appVersion: device().appVersion
                )
                return await service.request(SurveyAPI.SubmitPmf(request: request))
                    .domainResult("설문 전송")
                    .map { _ in }
            },
            submitPmfFollowUp: { topic, comment in
                let request = PmfFollowUpRequestDTO(topic: topic, comment: comment)
                return await service.request(SurveyAPI.SubmitPmfFollowUp(request: request))
                    .domainResult("설문 추가 답 전송")
                    .map { _ in }
            },
            skipPmfFollowUp: {
                await service.request(SurveyAPI.SkipPmfFollowUp())
                    .domainResult("설문 추가 질문 건너뛰기")
                    .map { _ in }
            }
        )
    }
}
