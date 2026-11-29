import Testing
@testable import FocusTimer

struct ReadableDurationTests {
    @Test(arguments: [
        (0, "1 minute"),
        (59, "1 minute"),
        (60, "1 minute"),
        (2764, "46 minutes"),
        (3600, "1 hour"),
        (4320, "1 hour 12 min"),
        (7200, "2 hours"),
    ])
    func 초를_사람이_읽는_길이로_바꾼다(seconds: Int, expected: String) {
        #expect(ReadableDuration.text(seconds: seconds) == expected)
    }
}
