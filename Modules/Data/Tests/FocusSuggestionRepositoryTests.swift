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

        let suggestions = try await repository.fetchGoalSuggestions().get()

        #expect(suggestions.goals == [FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500)])
        #expect(suggestions.history == .reported(true))
        let endpoint = try #require(service.endpoints.first as? FocusAPI.FetchGoalSuggestions)
        #expect(endpoint.path == "/api/v1/focus/suggestions")
        #expect(endpoint.method == .get)
    }

    @Test(arguments: [("PERSONALIZED", true), ("DEFAULT", false)])
    func 서버가_기록_보유_여부를_주지_않으면_추천의_종류로_미뤄_본다(type: String, hasHistory: Bool) async throws {
        let json = #"{"success": true, "data": {"type": "\#(type)", "suggestions": []}}"#
        let repository = FocusSuggestionRepository.live(service: FakeAPIService(.json(json)))

        let suggestions = try await repository.fetchGoalSuggestions().get()

        #expect(suggestions.history == .inferred(hasHistory))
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
