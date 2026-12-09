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

    /// 이 파일의 테스트는 세션 완료를 다루지 않는다. 보류 저장소는 테스트마다 따로 쓰는 빈 것을 넣는다.
    private func makeRepository(_ service: FakeAPIService) -> FocusSessionRepository {
        let defaults = UserDefaults(suiteName: "FocusSessionRepositoryTests.\(UUID().uuidString)")!
        return .live(service: service, store: PendingCompletionStore(defaults: defaults))
    }

    @Test func 시작하면_목표와_시간을_보내고_세션을_돌려준다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = makeRepository(service)

        let request = FocusSessionStart(goal: "Reading", targetDurationSeconds: 1500)
        let session = try await repository.startSession(request, "rain").get()

        #expect(session == Self.session)
        let endpoint = try #require(service.endpoints.first as? FocusAPI.Start)
        #expect(endpoint.path == "/api/v1/focus/start")
        #expect(endpoint.method == .post)
        let expected = StartSessionRequestDTO(
            name: "Reading",
            targetDurationSeconds: 1500,
            inputMethod: "CHIP",
            ambientSound: "rain"
        )
        #expect(endpoint.request == expected)
    }

    @Test func 쓴_배경음을_모르면_요청에_싣지_않는다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = makeRepository(service)

        _ = try await repository.startSession(FocusSessionStart(goal: "", targetDurationSeconds: 300), nil).get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.Start)
        let body = try JSONSerialization.jsonObject(with: JSONEncoder().encode(endpoint.request)) as? [String: Any]
        #expect(body?.keys.contains("ambientSound") == false)
    }

    // MARK: - 기기에서 만든 세션

    @Test func 기기에서_만든_세션이_도는_동안의_일은_서버를_부르지_않고_끝낸다() async throws {
        let service = FakeAPIService(.failure(.unknown("요청하지 않아야 한다")))
        let repository = makeRepository(service)
        let session = FocusSession.local(
            FocusSessionStart(goal: "Reading", targetDurationSeconds: 1500),
            uuid: UUID(),
            startedAt: Self.session.startedAt
        )

        try await repository.pauseSession(session.id).get()
        #expect(try await repository.resumeSession(session.id).get() == nil)
        try await repository.recordProgress(session.id, 60).get()
        try await repository.changeSessionTarget(session.id, 3600).get()
        try await repository.abandonSession(session, .userAbandoned(.discarded), "rain").get()
        let milestone = await repository.fetchMilestone(session.id, 1)

        #expect(milestone == .failure(.notFound))
        #expect(service.endpoints.isEmpty)
    }

    @Test func 진행_중인_세션에_막히면_conflict를_돌려준다() async {
        let repository = makeRepository(FakeAPIService(.failure(APIError.httpError(statusCode: 409, message: nil))))

        await #expect(throws: DomainError.conflict) {
            try await repository.startSession(FocusSessionStart(goal: "", targetDurationSeconds: 300), nil).get()
        }
    }

    @Test func 남은_세션을_정리하면_마지막_집중_시간과_정리_사유를_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = makeRepository(service)

        try await repository.abandonSession(Self.session, .staleCleanup, nil).get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.Abandon)
        #expect(endpoint.path == "/api/v1/focus/session-1/abandon")
        #expect(endpoint.method == .post)
        let expected = AbandonSessionRequestDTO(actualDurationSeconds: 120, endReason: "ZOMBIE_CLIENT")
        #expect(endpoint.request == expected)
    }

    @Test func 사용자가_그만두면_집중한_시간과_고른_이유를_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = makeRepository(service)

        try await repository.abandonSession(Self.session, .userAbandoned(.interrupted), "rain").get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.Abandon)
        let expected = AbandonSessionRequestDTO(
            actualDurationSeconds: 120,
            endReason: "USER_ABANDONED",
            failReason: "EXTERNAL",
            ambientSound: "rain"
        )
        #expect(endpoint.request == expected)
    }

    @Test func 목표_시간을_바꾸면_세션_경로에_새_목표_시간을_PATCH로_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = makeRepository(service)

        try await repository.changeSessionTarget("session-1", 3600).get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.ChangeTarget)
        #expect(endpoint.path == "/api/v1/focus/session-1/target")
        #expect(endpoint.method == .patch)
        #expect(endpoint.request == SessionTargetRequestDTO(targetDurationSeconds: 3600))
    }

    @Test func 서버가_목표_시간을_거절하면_invalid를_돌려준다() async {
        let repository = makeRepository(FakeAPIService(.failure(APIError.httpError(statusCode: 400, message: nil))))

        await #expect(throws: DomainError.invalid(statusCode: 400)) {
            try await repository.changeSessionTarget("session-1", 300).get()
        }
    }

    @Test func 멈춤과_다시_시작은_세션_경로로_보내고_다시_시작한_세션을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))
        let repository = makeRepository(service)

        try await repository.pauseSession("session-1").get()
        let resumed = try await repository.resumeSession("session-1").get()

        #expect(resumed == Self.session)
        let pause = try #require(service.endpoints.first as? FocusAPI.Pause)
        #expect(pause.path == "/api/v1/focus/session-1/pause")
        #expect(pause.method == .post)
        let resume = try #require(service.endpoints.last as? FocusAPI.Resume)
        #expect(resume.path == "/api/v1/focus/session-1/resume")
        #expect(resume.method == .post)
    }

    @Test func 진행_기록은_집중한_시간을_보낸다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))

        try await makeRepository(service).recordProgress("session-1", 95).get()

        let endpoint = try #require(service.endpoints.first as? FocusAPI.RecordProgress)
        #expect(endpoint.path == "/api/v1/focus/session-1/progress")
        #expect(endpoint.method == .post)
        #expect(endpoint.request == SessionProgressRequestDTO(actualDurationSeconds: 95))
    }

    @Test func 진행_중인_세션을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))

        let session = try await makeRepository(service).fetchCurrentSession().get()

        #expect(session == Self.session)
        #expect(service.endpoints.first is FocusAPI.FetchCurrent)
    }

    @Test func 되찾을_세션_목록을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": [\#(Self.sessionJSON)]}"#))

        let sessions = try await makeRepository(service).fetchClaimableSessions().get()

        #expect(sessions == [Self.session])
        let endpoint = try #require(service.endpoints.first as? FocusAPI.FetchClaimable)
        #expect(endpoint.path == "/api/v1/focus/claimable")
    }

    @Test func 되찾기는_세션_경로로_보내고_남긴_세션을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(#"{"success": true, "data": \#(Self.sessionJSON)}"#))

        let session = try await makeRepository(service).claimSession("session-1").get()

        #expect(session == Self.session)
        let endpoint = try #require(service.endpoints.first as? FocusAPI.Claim)
        #expect(endpoint.path == "/api/v1/focus/session-1/claim")
        #expect(endpoint.method == .post)
    }

    @Test func 응원은_닿은_분을_쿼리로_보내고_Entity로_바꾼다() async throws {
        let json = #"""
            {
              "success": true,
              "data": {
                "milestoneMinute": 5,
                "messageId": "5m_warmup",
                "message": "Engine's warming up!",
                "messageKo": "예열 완료!",
                "emoji": "🔥"
              }
            }
            """#
        let service = FakeAPIService(.json(json))

        let milestone = try await makeRepository(service).fetchMilestone("session-1", 5).get()

        #expect(milestone == FocusMilestone(id: "5m_warmup", minute: 5, message: "Engine's warming up!"))
        let endpoint = try #require(service.endpoints.first as? FocusAPI.FetchMilestone)
        #expect(endpoint.path == "/api/v1/focus/session-1/milestone")
        #expect(endpoint.method == .get)
        #expect(endpoint.query == ["milestoneMinute": "5"])
    }

    @Test func 요청이_취소되면_cancelled를_돌려준다() async {
        let repository = makeRepository(FakeAPIService(.failure(APIError.cancelled)))

        await #expect(throws: DomainError.cancelled) {
            try await repository.fetchClaimableSessions().get()
        }
    }
}
