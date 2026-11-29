import CoreNetwork
import Domain
import Testing
@testable import Data

struct FocusRestRepositoryTests {
    private static let restJSON = #"""
        {
          "success": true,
          "data": {
            "id": "rest-1",
            "focusSessionId": "session-1",
            "targetDurationSeconds": 300,
            "actualDurationSeconds": 40,
            "extensionCount": 0,
            "remainingExtensions": 2,
            "canExtend": true,
            "status": "IN_PROGRESS",
            "startedAt": "2026-02-03T01:00:00Z"
          }
        }
        """#
    private static let rest = FocusRest(
        id: "rest-1",
        targetDurationSeconds: 300,
        actualDurationSeconds: 40,
        canExtend: true
    )

    @Test func 시작하면_집중_세션과_쉴_시간을_보내고_휴식을_돌려준다() async throws {
        let service = FakeAPIService(.json(Self.restJSON))

        let rest = try await FocusRestRepository.live(service: service).startRest("session-1", 300).get()

        #expect(rest == Self.rest)
        let endpoint = try #require(service.endpoints.first as? RestAPI.Start)
        #expect(endpoint.path == "/api/v1/rest/start")
        #expect(endpoint.method == .post)
        #expect(endpoint.request == StartRestRequestDTO(focusSessionId: "session-1", targetDurationSeconds: 300))
    }

    @Test func 진행_중인_휴식에_막히면_conflict를_돌려준다() async {
        let service = FakeAPIService(.failure(APIError.httpError(statusCode: 409, message: nil)))

        await #expect(throws: DomainError.conflict) {
            try await FocusRestRepository.live(service: service).startRest("session-1", 300).get()
        }
    }

    @Test func 진행_중인_휴식을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(Self.restJSON))

        let rest = try await FocusRestRepository.live(service: service).fetchCurrentRest().get()

        #expect(rest == Self.rest)
        let endpoint = try #require(service.endpoints.first as? RestAPI.FetchCurrent)
        #expect(endpoint.path == "/api/v1/rest/current")
        #expect(endpoint.method == .get)
    }

    @Test func 건너뛰기는_휴식_경로로_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": {"id": "rest-1", "status": "SKIPPED"}}"#))

        try await FocusRestRepository.live(service: service).skipRest("rest-1").get()

        let endpoint = try #require(service.endpoints.first as? RestAPI.Skip)
        #expect(endpoint.path == "/api/v1/rest/rest-1/skip")
        #expect(endpoint.method == .post)
    }

    @Test func 끝내기는_쉰_시간을_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": {"id": "rest-1", "status": "COMPLETED"}}"#))

        try await FocusRestRepository.live(service: service).completeRest("rest-1", 280).get()

        let endpoint = try #require(service.endpoints.first as? RestAPI.Complete)
        #expect(endpoint.path == "/api/v1/rest/rest-1/complete")
        #expect(endpoint.method == .post)
        #expect(endpoint.request == CompleteRestRequestDTO(actualDurationSeconds: 280))
    }

    @Test func 연장하면_늘어난_시간과_더_연장할_수_있는지를_돌려준다() async throws {
        let json = #"""
            {
              "success": true,
              "data": {
                "id": "rest-1",
                "targetDurationSeconds": 600,
                "extensionCount": 1,
                "remainingExtensions": 0,
                "canExtend": false
              }
            }
            """#
        let service = FakeAPIService(.json(json))

        let extended = try await FocusRestRepository.live(service: service).extendRest("rest-1").get()

        #expect(extended == FocusRestExtension(targetDurationSeconds: 600, canExtend: false))
        let endpoint = try #require(service.endpoints.first as? RestAPI.Extend)
        #expect(endpoint.path == "/api/v1/rest/rest-1/extend")
        #expect(endpoint.method == .post)
    }
}
