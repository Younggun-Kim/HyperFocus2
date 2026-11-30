import ComposableArchitecture
import Domain
import Testing
@testable import Survey

@MainActor
struct PmfSurveyFeatureTests {
    private func makeStore(_ state: PmfSurveyFeature.State = .init()) -> TestStoreOf<PmfSurveyFeature> {
        TestStore(initialState: state) {
            PmfSurveyFeature()
        }
    }

    // MARK: - 답 고르기

    @Test func 답을_고르기_전에는_보낼_수_없고_이어지는_질문도_없다() async {
        let store = makeStore()

        #expect(store.state.canSubmit == false)
        #expect(store.state.topic == nil)
        await store.send(.view(.submitTapped))
    }

    @Test(arguments: [
        (PmfAnswer.veryDisappointed, PmfFollowUpTopic.mainBenefit as PmfFollowUpTopic?),
        (.somewhatDisappointed, .improvement),
        (.notDisappointed, nil),
    ])
    func 답을_고르면_그_답에_이어지는_질문을_묻는다(answer: PmfAnswer, topic: PmfFollowUpTopic?) async {
        let store = makeStore()

        await store.send(.view(.answerTapped(answer))) {
            $0.answer = answer
        }

        #expect(store.state.topic == topic)
        #expect(store.state.canSubmit)
    }

    @Test func 답을_바꾸면_앞_질문에_적은_답을_지운다() async {
        var state = PmfSurveyFeature.State()
        state.answer = .veryDisappointed
        state.comment = "Starting is easier"
        let store = makeStore(state)

        await store.send(.view(.answerTapped(.somewhatDisappointed))) {
            $0.answer = .somewhatDisappointed
            $0.comment = ""
        }
    }

    @Test func 같은_답을_다시_눌러도_적은_답은_남는다() async {
        var state = PmfSurveyFeature.State()
        state.answer = .veryDisappointed
        state.comment = "Starting is easier"
        let store = makeStore(state)

        await store.send(.view(.answerTapped(.veryDisappointed)))
    }

    // MARK: - 이어지는 질문

    @Test func 보기를_누르면_그_문장이_답이_되고_다시_누르면_지운다() async {
        var state = PmfSurveyFeature.State()
        state.answer = .somewhatDisappointed
        let store = makeStore(state)

        await store.send(.view(.choiceTapped("I want more sounds"))) {
            $0.comment = "I want more sounds"
            $0.isCommentFromChoice = true
        }
        await store.send(.view(.choiceTapped("I forget it exists"))) {
            $0.comment = "I forget it exists"
        }
        await store.send(.view(.choiceTapped("I forget it exists"))) {
            $0.comment = ""
            $0.isCommentFromChoice = false
        }
    }

    @Test func 고른_보기를_고쳐_쓸_수_있다() async {
        var state = PmfSurveyFeature.State()
        state.answer = .somewhatDisappointed
        state.comment = "I want more sounds"
        let store = makeStore(state)

        await store.send(.view(.commentChanged("I want more sounds, like rain"))) {
            $0.comment = "I want more sounds, like rain"
        }
    }

    // MARK: - 내기

    @Test func 적은_답이_없어도_고른_답만으로_낼_수_있다() async {
        var state = PmfSurveyFeature.State()
        state.answer = .somewhatDisappointed
        let store = makeStore(state)

        await store.send(.view(.submitTapped))
        await store.receive(\.delegate.submitted)
    }

    // MARK: - 이어지는 질문만 물을 때

    @Test func 이어지는_질문만_물을_때는_답을_바꿀_수_없다() async {
        let store = makeStore(PmfSurveyFeature.State(followUpTo: .veryDisappointed))

        #expect(store.state.topic == .mainBenefit)
        await store.send(.view(.answerTapped(.notDisappointed)))
    }

    @Test(arguments: ["", "  \n"])
    func 이어지는_질문만_물을_때는_적은_답이_있어야_낼_수_있다(comment: String) async {
        var state = PmfSurveyFeature.State(followUpTo: .somewhatDisappointed)
        state.comment = comment
        let store = makeStore(state)

        #expect(store.state.canSubmit == false)
        await store.send(.view(.submitTapped))
    }

    @Test func 닫기를_누르면_시트를_닫는다() async {
        let isDismissed = LockIsolated(false)
        let store = TestStore(initialState: PmfSurveyFeature.State()) {
            PmfSurveyFeature()
        } withDependencies: {
            $0.dismiss = DismissEffect { isDismissed.setValue(true) }
        }

        await store.send(.view(.closeTapped))
        #expect(isDismissed.value)
    }
}
