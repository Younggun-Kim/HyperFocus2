import Testing
@testable import FocusTimer

struct ShareCardContentTests {
    @Test(arguments: [
        (0, "1 minute"),
        (59, "1 minute"),
        (119, "1 minute"),
        (120, "2 minutes"),
        (1500, "25 minutes"),
    ])
    func 집중한_시간은_분으로_적고_1분이_안_돼도_1분으로_적는다(seconds: Int, expected: String) {
        #expect(ShareCardContent(actualSeconds: seconds, targetSeconds: 1500, goal: nil).duration == expected)
    }

    @Test(arguments: [
        (90, "Started. That's the hard part."),
        (180, "A short one counts."),
        (600, "Stayed with it."),
        (1500, "Full session, start to finish."),
    ])
    func 집중한_길이에_맞는_문구를_고른다(seconds: Int, expected: String) {
        #expect(ShareCardContent(actualSeconds: seconds, targetSeconds: 1500, goal: nil).headline == expected)
    }

    @Test func 목표_시간이_있으면_채운_비율과_함께_적는다() {
        let content = ShareCardContent(actualSeconds: 300, targetSeconds: 1500, goal: nil)

        #expect(content.target == "of 25")
        #expect(content.ratio == 0.2)
    }

    @Test func 목표_시간보다_오래_해도_비율은_1을_넘지_않는다() {
        #expect(ShareCardContent(actualSeconds: 2000, targetSeconds: 1500, goal: nil).ratio == 1)
    }

    @Test func 목표_시간이_없으면_적지_않고_다_채운_것으로_그린다() {
        let content = ShareCardContent(actualSeconds: 840, targetSeconds: 0, goal: nil)

        #expect(content.target == nil)
        #expect(content.ratio == 1)
    }

    @Test(arguments: [nil, "", "   "])
    func 목표를_적지_않았으면_목표를_넣지_않는다(goal: String?) {
        #expect(ShareCardContent(actualSeconds: 300, targetSeconds: 300, goal: goal).goal == nil)
    }

    @Test func 적은_목표는_앞뒤_공백을_떼고_넣는다() {
        #expect(ShareCardContent(actualSeconds: 300, targetSeconds: 300, goal: " Reading ").goal == "Reading")
    }
}
