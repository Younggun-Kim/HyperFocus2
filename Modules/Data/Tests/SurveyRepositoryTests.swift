import CoreNetwork
import Domain
import Testing
@testable import Data

struct SurveyRepositoryTests {
    private static let emptyJSON = #"{"success": true, "data": null}"#
    private let device = DeviceInfo(appVersion: "1.2.0", deviceModel: "iPhone17,1", osVersion: "18.0.0")

    private func repository(_ service: FakeAPIService) -> SurveyRepository {
        .live(service: service, device: { [device] in device })
    }

    // MARK: - 띄울 설문

    @Test(arguments: [
        (#"{"eligible": true, "round": "2026-11"}"#, SurveyPrompt.pmf),
        (#"{"eligible": false, "reason": "no_completed_session"}"#, .none),
        (#"{"eligible": false, "reason": "already_answered", "followUpPending": false, "answeredDisappointment": "VERY_DISAPPOINTED"}"#, .none),
        (#"{"eligible": false, "followUpPending": true, "answeredDisappointment": "VERY_DISAPPOINTED"}"#, .pmfFollowUp(.veryDisappointed)),
        (#"{"eligible": false, "followUpPending": true, "answeredDisappointment": "SOMEWHAT_DISAPPOINTED"}"#, .pmfFollowUp(.somewhatDisappointed)),
        (#"{"eligible": false, "followUpPending": true, "answeredDisappointment": "NOT_DISAPPOINTED"}"#, .pmfFollowUp(.notDisappointed)),
        (#"{"eligible": false, "followUpPending": true, "answeredDisappointment": "A_NEW_VALUE"}"#, .none),
        (#"{"eligible": false, "followUpPending": true}"#, .none),
    ])
    func 설문_대상_응답을_띄울_설문으로_바꾼다(data: String, prompt: SurveyPrompt) async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(data)}"#))

        let result = try await repository(service).fetchSurveyPrompt().get()

        #expect(result == prompt)
        let endpoint = try #require(service.endpoints.first as? SurveyAPI.FetchPmfEligibility)
        #expect(endpoint.path == "/api/v1/survey/pmf/eligibility")
        #expect(endpoint.method == .get)
    }

    @Test func 서버에_닿지_못하면_offline을_돌려준다() async {
        let service = FakeAPIService(.failure(APIError.networkError("offline")))

        await #expect(throws: DomainError.offline) {
            try await repository(service).fetchSurveyPrompt().get()
        }
    }

    // MARK: - 설문 보내기

    @Test(arguments: [
        (PmfAnswer.veryDisappointed, "VERY_DISAPPOINTED", "효용" as String?, nil as String?),
        (.somewhatDisappointed, "SOMEWHAT_DISAPPOINTED", nil, "효용"),
        (.notDisappointed, "NOT_DISAPPOINTED", nil, nil),
    ])
    func 적은_답은_고른_답에_맞는_칸에_넣어_보낸다(
        answer: PmfAnswer,
        apiValue: String,
        mainBenefit: String?,
        improvement: String?
    ) async throws {
        let service = FakeAPIService(.json(Self.emptyJSON))

        try await repository(service).submitPmfSurvey(answer, "효용").get()

        let endpoint = try #require(service.endpoints.first as? SurveyAPI.SubmitPmf)
        #expect(endpoint.path == "/api/v1/survey/pmf")
        #expect(endpoint.method == .post)
        #expect(endpoint.request == PmfSurveyRequestDTO(
            disappointment: apiValue,
            mainBenefit: mainBenefit,
            improvement: improvement,
            appVersion: "1.2.0"
        ))
    }

    @Test func 적은_답이_없으면_고른_답만_보낸다() async throws {
        let service = FakeAPIService(.json(Self.emptyJSON))

        try await repository(service).submitPmfSurvey(.veryDisappointed, nil).get()

        let endpoint = try #require(service.endpoints.first as? SurveyAPI.SubmitPmf)
        #expect(endpoint.request.mainBenefit == nil)
        #expect(endpoint.request.improvement == nil)
    }

    @Test func 서버가_거절하면_invalid를_돌려준다() async {
        let service = FakeAPIService(.failure(APIError.httpError(statusCode: 400, message: nil)))

        await #expect(throws: DomainError.invalid(statusCode: 400)) {
            try await repository(service).submitPmfSurvey(.veryDisappointed, nil).get()
        }
    }

    // MARK: - 이어지는 질문

    @Test func 이어지는_답은_질문에_맞는_칸_하나에만_넣어_보낸다() async throws {
        let service = FakeAPIService(.json(Self.emptyJSON))

        try await repository(service).submitPmfFollowUp(.improvement, "소리").get()

        let endpoint = try #require(service.endpoints.first as? SurveyAPI.SubmitPmfFollowUp)
        #expect(endpoint.path == "/api/v1/survey/pmf/follow-up")
        #expect(endpoint.method == .patch)
        #expect(endpoint.request.mainBenefit == nil)
        #expect(endpoint.request.improvement == "소리")
    }

    @Test func 답하지_않기로_한_것은_본문_없이_남긴다() async throws {
        let service = FakeAPIService(.json(Self.emptyJSON))

        try await repository(service).skipPmfFollowUp().get()

        let endpoint = try #require(service.endpoints.first as? SurveyAPI.SkipPmfFollowUp)
        #expect(endpoint.path == "/api/v1/survey/pmf/follow-up/skip")
        #expect(endpoint.method == .post)
    }
}
