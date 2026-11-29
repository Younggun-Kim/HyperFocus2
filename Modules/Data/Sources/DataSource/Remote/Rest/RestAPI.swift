import CoreNetwork

enum RestAPI {
    private static let path = "/api/v1/rest"

    struct Start: APIEndpoint, Equatable {
        typealias Response = RestDTO

        let request: StartRestRequestDTO

        var path: String { "\(RestAPI.path)/start" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    struct FetchCurrent: APIEndpoint, Equatable {
        typealias Response = RestDTO

        var path: String { "\(RestAPI.path)/current" }
        var method: HTTPMethod { .get }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Skip: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let restID: String

        var path: String { "\(RestAPI.path)/\(restID)/skip" }
        var method: HTTPMethod { .post }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Complete: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let restID: String
        let request: CompleteRestRequestDTO

        var path: String { "\(RestAPI.path)/\(restID)/complete" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    struct Extend: APIEndpoint, Equatable {
        typealias Response = RestExtensionDTO

        let restID: String

        var path: String { "\(RestAPI.path)/\(restID)/extend" }
        var method: HTTPMethod { .post }
    }
}
