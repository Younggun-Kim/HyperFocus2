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

    @Test func 속성을_적지_않으면_비어_있다() {
        #expect(AnalyticsEvent("click_logout").properties.isEmpty)
    }
}
