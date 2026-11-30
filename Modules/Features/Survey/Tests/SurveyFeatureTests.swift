import ComposableArchitecture
import Domain
import Testing
@testable import Survey

/// 보낸 답을 기록해 두는 곳.
private struct Sent: Equatable {
    var survey: [Submission] = []
    var followUp: [Submission] = []
    var skipCount = 0

    struct Submission: Equatable {
        let answer: PmfAnswer
        let comment: String
    }
}

@MainActor
struct SurveyFeatureTests {
    private let sent = LockIsolated(Sent())

    private func makeStore(
        initialState: SurveyFeature.State = .init(),
        prompt: Result<SurveyPrompt, DomainError> = .success(.none)
    ) -> TestStoreOf<SurveyFeature> {
        TestStore(initialState: initialState) {
            SurveyFeature()
        } withDependencies: { [sent] in
            $0.fetchSurveyPromptUseCase.execute = { prompt }
            $0.submitPmfSurveyUseCase.execute = { answer, comment in
                sent.withValue { $0.survey.append(.init(answer: answer, comment: comment)) }
                return .success(())
            }
            $0.submitPmfFollowUpUseCase.execute = { answer, comment in
                sent.withValue { $0.followUp.append(.init(answer: answer, comment: comment)) }
                return .success(())
            }
            $0.skipPmfFollowUpUseCase.execute = {
                sent.withValue { $0.skipCount += 1 }
                return .success(())
            }
        }
    }

    /// 설문이 떠 있는 상태
    private func promptedState(_ pmf: PmfSurveyFeature.State) -> SurveyFeature.State {
        var state = SurveyFeature.State()
        state.pmf = pmf
        state.isPrompted = true
        return state
    }

    // MARK: - 띄울 설문 찾기

    @Test func 띄울_설문이_있으면_답을_고르는_설문지를_띄운다() async {
        let store = makeStore(prompt: .success(.pmf))

        await store.send(.check)
        await store.receive(\.effect.promptResponse) {
            $0.pmf = PmfSurveyFeature.State()
            $0.isPrompted = true
        }
    }

    @Test func 이어지는_질문만_남았으면_고른_답을_넣어_띄운다() async {
        let store = makeStore(prompt: .success(.pmfFollowUp(.somewhatDisappointed)))

        await store.send(.check)
        await store.receive(\.effect.promptResponse) {
            $0.pmf = PmfSurveyFeature.State(followUpTo: .somewhatDisappointed)
            $0.isPrompted = true
        }
    }

    @Test(arguments: [Result<SurveyPrompt, DomainError>.success(.none), .failure(.offline)])
    func 띄울_설문이_없거나_찾지_못하면_아무것도_띄우지_않고_다음에_다시_찾는다(
        prompt: Result<SurveyPrompt, DomainError>
    ) async {
        let store = makeStore(prompt: prompt)

        await store.send(.check)
        await store.receive(\.effect.promptResponse)

        await store.send(.check)
        await store.receive(\.effect.promptResponse)
    }

    @Test func 이번_실행에서_이미_띄웠으면_다시_찾지_않는다() async {
        var state = SurveyFeature.State()
        state.isPrompted = true
        // 찾으면 띄울 설문이 있다. 찾지 않으므로 받는 액션이 없다.
        let store = makeStore(initialState: state, prompt: .success(.pmf))

        await store.send(.check)
    }

    @Test func 찾던_것을_그만두면_설문을_띄우지_않는다() async {
        let clock = TestClock()
        let store = TestStore(initialState: SurveyFeature.State()) {
            SurveyFeature()
        } withDependencies: {
            $0.fetchSurveyPromptUseCase.execute = {
                try? await clock.sleep(for: .seconds(1))
                return .success(.pmf)
            }
        }

        await store.send(.check)
        await store.send(.cancelCheck)
        await clock.advance(by: .seconds(1))
    }

    // MARK: - 답 보내기

    @Test func 설문지를_내면_시트를_닫고_답을_보낸다() async {
        var pmf = PmfSurveyFeature.State()
        pmf.answer = .veryDisappointed
        pmf.comment = "Starting is easier"
        let store = makeStore(initialState: promptedState(pmf))

        await store.send(.pmf(.presented(.view(.submitTapped))))
        await store.receive(\.pmf.presented.delegate.submitted) {
            $0.pmf = nil
        }
        await store.finish()

        #expect(sent.value == Sent(survey: [.init(answer: .veryDisappointed, comment: "Starting is easier")]))
    }

    @Test func 이어지는_질문의_답은_따로_보낸다() async {
        var pmf = PmfSurveyFeature.State(followUpTo: .somewhatDisappointed)
        pmf.comment = "I want more sounds"
        let store = makeStore(initialState: promptedState(pmf))

        await store.send(.pmf(.presented(.view(.submitTapped))))
        await store.receive(\.pmf.presented.delegate.submitted) {
            $0.pmf = nil
        }
        await store.finish()

        #expect(sent.value == Sent(followUp: [.init(answer: .somewhatDisappointed, comment: "I want more sounds")]))
    }

    // MARK: - 닫기

    @Test func 설문지를_그냥_닫으면_아무것도_보내지_않는다() async {
        let store = makeStore(initialState: promptedState(PmfSurveyFeature.State()))

        await store.send(.pmf(.dismiss)) {
            $0.pmf = nil
        }
        await store.finish()

        #expect(sent.value == Sent())
    }

    @Test func 이어지는_질문을_닫으면_답하지_않기로_했다고_남긴다() async {
        let store = makeStore(initialState: promptedState(PmfSurveyFeature.State(followUpTo: .veryDisappointed)))

        await store.send(.pmf(.dismiss)) {
            $0.pmf = nil
        }
        await store.finish()

        #expect(sent.value == Sent(skipCount: 1))
    }

    @Test func 건너뛰기_버튼도_닫는_것과_같다() async {
        let store = makeStore(initialState: promptedState(PmfSurveyFeature.State(followUpTo: .veryDisappointed)))

        await store.send(.pmf(.presented(.view(.closeTapped))))
        await store.receive(\.pmf.dismiss) {
            $0.pmf = nil
        }
        await store.finish()

        #expect(sent.value == Sent(skipCount: 1))
    }
}
