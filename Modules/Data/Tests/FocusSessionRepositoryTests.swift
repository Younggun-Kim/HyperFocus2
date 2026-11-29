import CoreNetwork
import Domain
import Foundation
import Testing
@testable import Data

struct FocusSessionRepositoryTests {
    private static let sessionJSON = #"""
        {
          "id": "session-1",
          "name": "Reading",
          "targetDurationSeconds": 1500,
          "actualDurationSeconds": 120,
          "startedAt": "2026-02-03T01:00:00Z",
          "status": "IN_PROGRESS"
        }
        """#
    private static let session = FocusSession(
        id: "session-1",
        goal: "Reading",
        targetDurationSeconds: 1500,
        actualDurationSeconds: 120,
        startedAt: Date(timeIntervalSince1970: 1_770_080_400)  // 2026-02-03T01:00:00Z
    )

    @Test func 시작하면_목표와_시간을_보내고_세션을_돌려준다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = FocusSessionRepository.live(service: service)

        let request = FocusSessionStart(goal: "Reading", targetDurationSeconds: 1500)
        let session = try await repository.startSession(request).get()

        #expect(session == Self.session)
        let endpoint = try #require(service.endpoints.first as? FocusAPI.Start)
        #expect(endpoint.path == "/api/v1/focus/start")
        #expect(endpoint.method == .post)
        let expected = StartSessionRequestDTO(name: "Reading", targetDurationSeconds: 1500, inputMethod: "CHIP")
        #expect(endpoint.request == expected)
    }

    @Test func 진행_중인_세션에_막히면_conflict를_돌려준다() async {
        let repository = FocusSessionRepository.live(
            service: FakeAPIService(.failure(APIError.httpError(statusCode: 409, message: nil)))
        )

        await #expect(throws: DomainError.conflict) {
            try await repository.startSession(FocusSessionStart(goal: "", targetDurationSeconds: 300)).get()
        }
    }

    @Test func 남은_세션을_정리하면_마지막_집중_시간과_정리_사유를_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = FocusSessionRepository.live(service: service)

        try await repository.abandonSession(Self.session, .staleCleanup).get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.Abandon)
        #expect(endpoint.path == "/api/v1/focus/session-1/abandon")
        #expect(endpoint.method == .post)
        let expected = AbandonSessionRequestDTO(actualDurationSeconds: 120, endReason: "ZOMBIE_CLIENT")
        #expect(endpoint.request == expected)
    }

    @Test func 진행_중인_세션을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))

        let session = try await FocusSessionRepository.live(service: service).fetchCurrentSession().get()

        #expect(session == Self.session)
        #expect(service.endpoints.first is FocusAPI.FetchCurrent)
    }

    @Test func 되찾을_세션_목록을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": [\#(Self.sessionJSON)]}"#))

        let sessions = try await FocusSessionRepository.live(service: service).fetchClaimableSessions().get()

        #expect(sessions == [Self.session])
        let endpoint = try #require(service.endpoints.first as? FocusAPI.FetchClaimable)
        #expect(endpoint.path == "/api/v1/focus/claimable")
    }

    @Test func 되찾기는_세션_경로로_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))

        try await FocusSessionRepository.live(service: service).claimSession("session-1").get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.Claim)
        #expect(endpoint.path == "/api/v1/focus/session-1/claim")
        #expect(endpoint.method == .post)
    }

    @Test func 요청이_취소되면_cancelled를_돌려준다() async {
        let repository = FocusSessionRepository.live(service: FakeAPIService(.failure(APIError.cancelled)))

        await #expect(throws: DomainError.cancelled) {
            try await repository.fetchClaimableSessions().get()
        }
    }
}
