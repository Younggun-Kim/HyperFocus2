import Domain

extension DomainError {
    /// 분석 이벤트의 `reason` 속성에 싣는 값. 대시보드가 읽는 값이라 바꾸면 이전 데이터와 이어지지 않는다.
    public var analyticsReason: String {
        switch self {
        case .offline: "network"
        case .serverUnavailable: "server_error"
        case .unauthorized, .signedOut: "auth"
        case .notFound: "http_404"
        case .invalid: "http_400"
        case .conflict: "http_409"
        case .cancelled: "cancelled"
        case .unknown: "unknown"
        }
    }
}
