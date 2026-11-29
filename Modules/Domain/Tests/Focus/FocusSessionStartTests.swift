import Domain
import Testing

struct FocusSessionStartTests {
    @Test func 목표의_앞뒤_공백을_지운다() {
        #expect(FocusSessionStart(goal: "  Reading \n", targetDurationSeconds: 300).goal == "Reading")
    }

    @Test func 목표가_비어_있으면_없는_것으로_본다() {
        #expect(FocusSessionStart(goal: "   ", targetDurationSeconds: 300).goal == nil)
    }
}
