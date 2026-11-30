import Domain
import Testing
@testable import BaseFeature

struct DomainErrorAnalyticsReasonTests {
    /// 대시보드가 읽는 값이다. 바꾸면 이전 데이터와 이어지지 않는다.
    @Test(arguments: [
        (DomainError.offline, "network"),
        (.serverUnavailable, "server_error"),
        (.unauthorized, "auth"),
        (.signedOut, "auth"),
        (.notFound, "http_404"),
        (.invalid, "http_400"),
        (.conflict, "http_409"),
        (.cancelled, "cancelled"),
        (.unknown, "unknown"),
    ])
    func 실패_이유를_원본_앱과_같은_값으로_남긴다(error: DomainError, reason: String) {
        #expect(error.analyticsReason == reason)
    }
}
