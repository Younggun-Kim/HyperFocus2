import CoreNetwork
import Domain
import Testing
@testable import Data

struct DomainErrorMappingTests {
    @Test(arguments: [
        (APIError.networkError("timeout"), DomainError.offline),
        (.tokenNotFound, .signedOut),
        (.sessionExpired, .unauthorized(statusCode: nil)),
        (.httpError(statusCode: 401, message: nil), .unauthorized(statusCode: 401)),
        (.httpError(statusCode: 403, message: nil), .unauthorized(statusCode: 403)),
        (.httpError(statusCode: 404, message: nil), .notFound),
        (.httpError(statusCode: 400, message: "잘못된 값"), .invalid(statusCode: 400)),
        (.httpError(statusCode: 409, message: nil), .conflict),
        (.httpError(statusCode: 422, message: nil), .invalid(statusCode: 422)),
        (.httpError(statusCode: 500, message: nil), .serverUnavailable),
        (.httpError(statusCode: 503, message: nil), .serverUnavailable),
        (.httpError(statusCode: 418, message: nil), .unexpectedStatus(418)),
        (.decodingError("bad"), .malformedResponse),
        (.unknown("?"), .unknown),
        (.cancelled, .cancelled),
    ])
    func APIError를_Domain_에러로_바꾼다(error: APIError, expected: DomainError) {
        #expect(DomainError(error) == expected)
    }

    @Test func 토큰_갱신_응답을_AuthToken으로_바꾼다() {
        let dto = TokenResponseDTO(accessToken: "access", refreshToken: "refresh", tokenType: "Bearer")

        #expect(dto.toAuthToken() == AuthToken(accessToken: "access", refreshToken: "refresh", tokenType: "Bearer"))
    }

    @Test func 토큰_갱신은_인증_없이_보낸다() {
        #expect(AuthAPI.Refresh(refreshToken: "refresh").requiresAuth == false)
    }
}
