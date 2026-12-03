import Dependencies
import Domain
import Testing

struct SurveyUseCaseTests {
    // MARK: - 띄울 설문

    @Test(arguments: [
        SurveyPrompt.none,
        .pmf,
        .pmfFollowUp(.veryDisappointed),
        .pmfFollowUp(.somewhatDisappointed),
    ])
    func 저장소가_알려_준_설문을_그대로_돌려준다(prompt: SurveyPrompt) async throws {
        let result = try await withDependencies {
            $0.surveyRepository.fetchSurveyPrompt = { .success(prompt) }
        } operation: {
            try await FetchSurveyPromptUseCase.liveValue.execute().get()
        }

        #expect(result == prompt)
    }

    @Test func 이어서_물을_것이_없는_답이면_띄우지_않는다() async throws {
        let result = try await withDependencies {
            $0.surveyRepository.fetchSurveyPrompt = { .success(.pmfFollowUp(.notDisappointed)) }
        } operation: {
            try await FetchSurveyPromptUseCase.liveValue.execute().get()
        }

        #expect(result == SurveyPrompt.none)
    }

    @Test func 띄울_설문을_찾지_못하면_Domain_에러를_그대로_돌려준다() async {
        await #expect(throws: DomainError.offline) {
            try await withDependencies {
                $0.surveyRepository.fetchSurveyPrompt = { .failure(.offline) }
            } operation: {
                try await FetchSurveyPromptUseCase.liveValue.execute().get()
            }
        }
    }

    // MARK: - 설문 보내기

    @Test(arguments: [
        (PmfAnswer.veryDisappointed, "  Starting is easier \n", "Starting is easier" as String?),
        (.somewhatDisappointed, "I want more sounds", "I want more sounds"),
        (.somewhatDisappointed, "  \n", nil),
        (.notDisappointed, "지워지는 글", nil),
    ])
    func 설문은_적은_답을_다듬어_보낸다(answer: PmfAnswer, comment: String, sent: String?) async throws {
        let received = LockIsolated<(PmfAnswer, String?)?>(nil)

        try await withDependencies {
            $0.surveyRepository.submitPmfSurvey = { answer, comment in
                received.setValue((answer, comment))
                return .success(())
            }
        } operation: {
            try await SubmitPmfSurveyUseCase.liveValue.execute(answer, comment).get()
        }

        #expect(received.value?.0 == answer)
        #expect(received.value?.1 == sent)
    }

    // MARK: - 이어지는 질문

    @Test(arguments: [
        (PmfAnswer.veryDisappointed, PmfFollowUpTopic.mainBenefit),
        (.somewhatDisappointed, .improvement),
    ])
    func 이어지는_답은_고른_답에_맞는_질문으로_보낸다(answer: PmfAnswer, topic: PmfFollowUpTopic) async throws {
        let received = LockIsolated<(PmfFollowUpTopic, String)?>(nil)

        try await withDependencies {
            $0.surveyRepository.submitPmfFollowUp = { topic, comment in
                received.setValue((topic, comment))
                return .success(())
            }
        } operation: {
            try await SubmitPmfFollowUpUseCase.liveValue.execute(answer, " 한 줄 ").get()
        }

        #expect(received.value?.0 == topic)
        #expect(received.value?.1 == "한 줄")
    }

    @Test(arguments: [
        (PmfAnswer.somewhatDisappointed, "   "),
        (.notDisappointed, "물은 적 없는 답"),
    ])
    func 보낼_답이_없으면_저장소를_부르지_않고_invalid를_돌려준다(answer: PmfAnswer, comment: String) async {
        // 저장소에 mock을 넣지 않았다. 부르면 테스트가 실패한다.
        await #expect(throws: DomainError.invalid(statusCode: nil)) {
            try await SubmitPmfFollowUpUseCase.liveValue.execute(answer, comment).get()
        }
    }

    @Test func 답하지_않기로_한_것을_저장소에_남긴다() async throws {
        let isSkipped = LockIsolated(false)

        try await withDependencies {
            $0.surveyRepository.skipPmfFollowUp = {
                isSkipped.setValue(true)
                return .success(())
            }
        } operation: {
            try await SkipPmfFollowUpUseCase.liveValue.execute().get()
        }

        #expect(isSkipped.value)
    }
}
