import CoreNetwork

/// 설문 API. 이 enum은 이름 공간이고, API 하나가 타입 하나다.
enum SurveyAPI {
    private static let path = "/api/v1/survey/pmf"

    struct FetchPmfEligibility: APIEndpoint, Equatable {
        typealias Response = PmfEligibilityResponseDTO

        var path: String { "\(SurveyAPI.path)/eligibility" }
        var method: HTTPMethod { .get }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct SubmitPmf: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let request: PmfSurveyRequestDTO

        var path: String { SurveyAPI.path }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    struct SubmitPmfFollowUp: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let request: PmfFollowUpRequestDTO

        var path: String { "\(SurveyAPI.path)/follow-up" }
        var method: HTTPMethod { .patch }
        var body: (any Encodable & Sendable)? { request }
    }

    struct SkipPmfFollowUp: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        var path: String { "\(SurveyAPI.path)/follow-up/skip" }
        var method: HTTPMethod { .post }
    }
}
