import Testing
@testable import Analytics

struct AnalyticsEventTests {
    @Test func 속성은_리터럴로_적는다() {
        let event = AnalyticsEvent(
            "start_focus_session",
            properties: ["session_id": "1", "target_duration": 1_500, "ratio": 0.5, "is_offline": true]
        )

        #expect(event.properties == [
            "session_id": .string("1"),
            "target_duration": .int(1_500),
            "ratio": .double(0.5),
            "is_offline": .bool(true),
        ])
    }

    @Test func 값이_없는_속성은_키째_뺀다() {
        let targetDuration: Int? = nil
        let properties = [String: AnalyticsValue](compacting: [
            "session_id": "1",
            "target_duration": targetDuration.map(AnalyticsValue.int),
        ])

        #expect(properties == ["session_id": "1"])
    }

    @Test func SDK에는_감싸지_않은_값을_넘긴다() {
        #expect(AnalyticsValue.string("a").rawValue as? String == "a")
        #expect(AnalyticsValue.int(3).rawValue as? Int == 3)
        #expect(AnalyticsValue.double(0.5).rawValue as? Double == 0.5)
        #expect(AnalyticsValue.bool(true).rawValue as? Bool == true)
    }
}
