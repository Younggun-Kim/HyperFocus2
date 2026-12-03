import Domain
import Testing
@testable import BaseFeature

struct DomainErrorAnalyticsReasonTests {
    /// 대시보드가 읽는 값이다. 바꾸면 이전 데이터와 이어지지 않는다.
    @Test(arguments: [
        (DomainError.offline, "network"),
        (.serverUnavailable, "server_error"),
        (.unauthorized(statusCode: nil), "auth"),
        (.unauthorized(statusCode: 401), "http_401"),
        (.unauthorized(statusCode: 403), "http_403"),
        (.signedOut, "auth"),
        (.notFound, "http_404"),
        (.invalid(statusCode: 400), "http_400"),
        (.invalid(statusCode: 422), "http_422"),
        (.invalid(statusCode: nil), "http_400"),
        (.conflict, "http_409"),
        (.unexpectedStatus(418), "http_418"),
        (.malformedResponse, "decoding"),
        (.cancelled, "cancelled"),
        (.unknown, "unknown"),
    ])
    func 실패_이유를_원본_앱과_같은_값으로_남긴다(error: DomainError, reason: String) {
        #expect(error.analyticsReason == reason)
    }
}
