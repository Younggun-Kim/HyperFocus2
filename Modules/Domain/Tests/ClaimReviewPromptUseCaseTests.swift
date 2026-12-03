import Dependencies
import Domain
import Testing

struct ClaimReviewPromptUseCaseTests {
    /// 기록 하나로 UseCase를 부르고, 답과 남은 기록을 돌려준다.
    private func claim(
        history: ReviewPromptHistory,
        satisfaction: FocusSatisfaction? = nil,
        appVersion: String = "2.0.0",
        isInternalTraffic: Bool = false
    ) async -> (shouldPrompt: Result<Bool, DomainError>, saved: ReviewPromptHistory?) {
        let result = await claimDecision(
            history: history,
            satisfaction: satisfaction,
            appVersion: appVersion,
            isInternalTraffic: isInternalTraffic
        )
        return (result.decision.map(\.shouldPrompt), result.saved)
    }

    private func claimDecision(
        history: ReviewPromptHistory,
        satisfaction: FocusSatisfaction? = nil,
        appVersion: String = "2.0.0",
        isInternalTraffic: Bool = false
    ) async -> (decision: Result<ReviewPromptDecision, DomainError>, saved: ReviewPromptHistory?) {
        let saved = LockIsolated<ReviewPromptHistory?>(nil)
        let result = await withDependencies {
            $0.reviewPromptRepository.fetchReviewPromptHistory = { .success(history) }
            $0.reviewPromptRepository.updateReviewPromptHistory = { history in
                saved.setValue(history)
                return .success(())
            }
            $0.internalTrafficRepository.isInternalTraffic = { isInternalTraffic }
        } operation: {
            await ClaimReviewPromptUseCase.liveValue.execute(satisfaction, appVersion)
        }
        return (result, saved.value)
    }

    @Test func 첫_세션을_남기면_묻고_이_버전에서_물은_것으로_남긴다() async {
        let result = await claim(history: ReviewPromptHistory())

        #expect(result.shouldPrompt == .success(true))
        #expect(result.saved == ReviewPromptHistory(completedSessionCount: 1, lastPromptedVersion: "2.0.0"))
    }

    @Test func 이미_물은_버전에서는_세기만_하고_묻지_않는다() async {
        let history = ReviewPromptHistory(completedSessionCount: 3, lastPromptedVersion: "2.0.0")

        let result = await claim(history: history)

        #expect(result.shouldPrompt == .success(false))
        #expect(result.saved == ReviewPromptHistory(completedSessionCount: 4, lastPromptedVersion: "2.0.0"))
    }

    @Test func 버전이_바뀌면_다시_묻는다() async {
        let history = ReviewPromptHistory(completedSessionCount: 3, lastPromptedVersion: "1.9.0")

        let result = await claim(history: history)

        #expect(result.shouldPrompt == .success(true))
        #expect(result.saved?.lastPromptedVersion == "2.0.0")
    }

    @Test func 산만했다고_답한_직후에는_세기만_하고_묻지_않는다() async {
        let result = await claim(history: ReviewPromptHistory(), satisfaction: .distracted)

        #expect(result.shouldPrompt == .success(false))
        // 물은 버전을 남기지 않아 다음 좋은 세션에서 물을 수 있다.
        #expect(result.saved == ReviewPromptHistory(completedSessionCount: 1))
    }

    @Test(arguments: [FocusSatisfaction.hyperfocus, .good])
    func 좋았다고_답했으면_묻는다(satisfaction: FocusSatisfaction) async {
        let result = await claim(history: ReviewPromptHistory(), satisfaction: satisfaction)

        #expect(result.shouldPrompt == .success(true))
    }

    @Test func 묻지_않으면_이유와_센_세션_수를_함께_돌려준다() async {
        let history = ReviewPromptHistory(completedSessionCount: 3, lastPromptedVersion: "2.0.0")
        let decide = { (satisfaction: FocusSatisfaction?, version: String) in
            await withDependencies {
                $0.reviewPromptRepository.fetchReviewPromptHistory = { .success(history) }
                $0.reviewPromptRepository.updateReviewPromptHistory = { _ in .success(()) }
                $0.internalTrafficRepository.isInternalTraffic = { false }
            } operation: {
                await ClaimReviewPromptUseCase.liveValue.execute(satisfaction, version)
            }
        }

        #expect(
            await decide(nil, "2.0.0")
                == .success(ReviewPromptDecision(verdict: .alreadyPromptedThisVersion, completedSessionCount: 4))
        )
        // 산만했다는 답이 물은 버전보다 먼저다.
        #expect(
            await decide(.distracted, "2.0.0")
                == .success(ReviewPromptDecision(verdict: .distracted, completedSessionCount: 4))
        )
        #expect(await decide(nil, "2.1.0") == .success(ReviewPromptDecision(verdict: .prompt, completedSessionCount: 4)))
    }

    @Test func 기록을_읽지_못하면_묻지_않고_에러를_돌려준다() async {
        // updateReviewPromptHistory를 넣지 않았다. 불리면 테스트가 실패한다.
        let result = await withDependencies {
            $0.reviewPromptRepository.fetchReviewPromptHistory = { .failure(.unknown) }
        } operation: {
            await ClaimReviewPromptUseCase.liveValue.execute(nil, "2.0.0")
        }

        #expect(result == .failure(.unknown))
    }

    @Test func 내부_트래픽이면_세기만_하고_묻지_않는다() async {
        let result = await claimDecision(history: ReviewPromptHistory(), isInternalTraffic: true)

        #expect(result.decision.map(\.verdict) == .success(.internalTraffic))
        // 물은 버전을 남기지 않는다.
        #expect(result.saved == ReviewPromptHistory(completedSessionCount: 1))
    }
}
