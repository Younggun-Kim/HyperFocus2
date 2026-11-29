import CoreNetwork
import Domain
import Testing
@testable import Data

struct FocusSuggestionRepositoryTests {
    private static let goalsJSON = #"""
        {
          "success": true,
          "data": {
            "type": "PERSONALIZED",
            "hasHistory": true,
            "suggestions": [{"label": "25min", "durationSeconds": 1500, "name": "Reading"}]
          }
        }
        """#

    private static let durationsJSON = #"""
        {
          "success": true,
          "data": [
            {"label": "5min", "durationSeconds": 300},
            {"label": "25min", "durationSeconds": 1500}
          ]
        }
        """#

    @Test func 목표_추천을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(Self.goalsJSON))
        let repository = FocusSuggestionRepository.live(service: service)

        let goals = try await repository.fetchGoalSuggestions().get()

        #expect(goals == [FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500)])
        let endpoint = try #require(service.endpoints.first as? FocusAPI.FetchGoalSuggestions)
        #expect(endpoint.path == "/api/v1/focus/suggestions")
        #expect(endpoint.method == .get)
    }

    @Test func 시간_추천을_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(Self.durationsJSON))
        let repository = FocusSuggestionRepository.live(service: service)

        let durations = try await repository.fetchDurationSuggestions().get()

        let expected = [
            FocusDuration(seconds: 300, label: "5min"),
            FocusDuration(seconds: 1500, label: "25min"),
        ]
        #expect(durations == expected)
        let endpoint = try #require(service.endpoints.first as? FocusAPI.FetchDurationSuggestions)
        #expect(endpoint.path == "/api/v1/focus/suggestions/default")
    }

    @Test func 통신_에러는_Domain_에러로_바꿔_돌려준다() async {
        let service = FakeAPIService(.failure(APIError.networkError("offline")))
        let repository = FocusSuggestionRepository.live(service: service)

        await #expect(throws: DomainError.offline) {
            try await repository.fetchDurationSuggestions().get()
        }
    }
}
