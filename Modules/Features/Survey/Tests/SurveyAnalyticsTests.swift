import Analytics
import ComposableArchitecture
import Domain
import Testing
@testable import Survey

/// 보낸 이벤트만 본다. 적은 글은 싣지 않는다.
@MainActor
struct SurveyAnalyticsTests {
    private let events = LockIsolated<[AnalyticsEvent]>([])

    /// 설문지가 떠 있는 상태에서 시작한다. 답을 보내는 것은 부모(`SurveyFeature`)다.
    private func makeStore(
        _ pmf: PmfSurveyFeature.State = .init(),
        submit: Result<Void, DomainError> = .success(())
    ) -> TestStoreOf<SurveyFeature> {
        var state = SurveyFeature.State()
        state.pmf = pmf
        state.isPrompted = true
        let store = TestStore(initialState: state) {
            SurveyFeature()
        } withDependencies: { [events] in
            $0.submitPmfSurveyUseCase.execute = { _, _ in submit }
            $0.submitPmfFollowUpUseCase.execute = { _, _ in submit }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        return store
    }

    private func submitted(answer: AnalyticsValue, written: Bool, source: AnalyticsValue) -> [AnalyticsEvent] {
        [
            AnalyticsEvent(
                "submit_pmf_survey",
                properties: ["answer": answer, "has_written_answer": .bool(written), "answer_source": source]
            ),
        ]
    }

    @Test func 답만_고르고_내면_적지_않은_것으로_남긴다() async {
        let store = makeStore()

        await store.send(.pmf(.presented(.view(.answerTapped(.notDisappointed)))))
        await store.send(.pmf(.presented(.view(.submitTapped))))
        await store.finish()

        #expect(events.value == submitted(answer: "NOT_DISAPPOINTED", written: false, source: "none"))
    }

    @Test func 보기를_눌러_채웠으면_chip으로_남긴다() async {
        let store = makeStore()

        await store.send(.pmf(.presented(.view(.answerTapped(.veryDisappointed)))))
        await store.send(.pmf(.presented(.view(.choiceTapped("It keeps me on task")))))
        await store.send(.pmf(.presented(.view(.submitTapped))))
        await store.finish()

        #expect(events.value == submitted(answer: "VERY_DISAPPOINTED", written: true, source: "chip"))
    }

    @Test func 보기를_고른_뒤_고쳐_적었으면_typed로_남긴다() async {
        let store = makeStore(PmfSurveyFeature.State(followUpTo: .somewhatDisappointed))

        await store.send(.pmf(.presented(.view(.choiceTapped("More sounds")))))
        await store.send(.pmf(.presented(.view(.commentChanged("More sounds, please")))))
        await store.send(.pmf(.presented(.view(.submitTapped))))
        await store.finish()

        #expect(events.value == submitted(answer: "SOMEWHAT_DISAPPOINTED", written: true, source: "typed"))
    }

    @Test func 서버가_답을_받지_못하면_남기지_않는다() async {
        let store = makeStore(submit: .failure(.offline))

        await store.send(.pmf(.presented(.view(.answerTapped(.notDisappointed)))))
        await store.send(.pmf(.presented(.view(.submitTapped))))
        await store.finish()

        #expect(events.value.isEmpty)
    }
}
