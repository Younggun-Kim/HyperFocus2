import CoreNetwork

/// 푸시 토큰 API. 이 enum은 이름 공간이고, API 하나가 타입 하나다.
enum PushTokenAPI {
    /// 같은 토큰을 다시 보내면 서버가 지금 계정의 것으로 바꿔 남긴다. 응답 본문은 쓰지 않는다.
    struct Register: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let request: RegisterPushTokenRequestDTO

        var path: String { "/api/v1/device-tokens" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }
}
