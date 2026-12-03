/// 계층을 넘어 Feature까지 올라가는 공통 에러.
///
/// Data가 `APIError`·저장소 에러를 이 타입으로 바꿔서 `Result`의 실패로 돌려준다. 사용자 문구는 넣지 않는다(Feature가 만든다).
public enum DomainError: Error, Sendable, Equatable {
    /// 서버에 닿지 못함(오프라인, 타임아웃)
    case offline
    /// 서버가 요청을 처리하지 못함(서버 장애)
    case serverUnavailable
    /// 인증이 거절됐거나 만료됨. 화면 이동은 App의 `RootFeature`가 맡는다.
    /// 서버가 401·403으로 거절했으면 그 상태 코드, 토큰 갱신에 실패해 만료됐으면 nil이다
    case unauthorized(statusCode: Int?)
    /// 기기에 계정이 없음. 계정을 만들 때 서버에 닿지 못했다
    case signedOut
    /// 찾는 데이터가 없음
    case notFound
    /// 요청이 잘못된 값이라 거절됨. 서버가 거절했으면 그 상태 코드(400·422), 기기에서 판단했으면 nil이다
    case invalid(statusCode: Int?)
    /// 이미 있는 대상과 겹침(예: 다른 계정에 연동된 Apple 계정)
    case conflict
    /// 따로 이름 붙이지 않은 상태 코드로 거절됨
    case unexpectedStatus(Int)
    /// 서버 응답을 읽지 못함
    case malformedResponse
    /// 그 밖의 실패. 원본은 Data가 로깅한다
    case unknown
    /// 요청이 취소됨. 실패가 아니라 흐름이라 Feature는 알리지 않는다
    case cancelled
}

extension DomainError {
    /// 요청이 서버에서 처리되지 못했다. 서버가 받고 거절한 것과 구분한다.
    public var isServerUnreachable: Bool {
        switch self {
        case .offline, .serverUnavailable, .signedOut: true
        case .unauthorized, .notFound, .invalid, .conflict, .unexpectedStatus, .malformedResponse, .unknown, .cancelled:
            false
        }
    }
}
