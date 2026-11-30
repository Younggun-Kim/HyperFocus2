import Analytics
import ComposableArchitecture
import Domain
import Testing
@testable import Survey

/// 보낸 이벤트만 본다. 적은 글은 싣지 않는다.
@MainActor
struct SurveyAnalyticsTests {
    private let events = LockIsolated<[AnalyticsEvent]>([])

    private func makeStore(_ state: PmfSurveyFeature.State = .init()) -> TestStoreOf<PmfSurveyFeature> {
        let store = TestStore(initialState: state) {
            PmfSurveyFeature()
        } withDependencies: { [events] in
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

        await store.send(.view(.answerTapped(.notDisappointed)))
        await store.send(.view(.submitTapped))
        await store.finish()

        #expect(events.value == submitted(answer: "NOT_DISAPPOINTED", written: false, source: "none"))
    }

    @Test func 보기를_눌러_채웠으면_chip으로_남긴다() async {
        let store = makeStore()

        await store.send(.view(.answerTapped(.veryDisappointed)))
        await store.send(.view(.choiceTapped("It keeps me on task")))
        await store.send(.view(.submitTapped))
        await store.finish()

        #expect(events.value == submitted(answer: "VERY_DISAPPOINTED", written: true, source: "chip"))
    }

    @Test func 보기를_고른_뒤_고쳐_적었으면_typed로_남긴다() async {
        let store = makeStore(PmfSurveyFeature.State(followUpTo: .somewhatDisappointed))

        await store.send(.view(.choiceTapped("More sounds")))
        await store.send(.view(.commentChanged("More sounds, please")))
        await store.send(.view(.submitTapped))
        await store.finish()

        #expect(events.value == submitted(answer: "SOMEWHAT_DISAPPOINTED", written: true, source: "typed"))
    }
}
