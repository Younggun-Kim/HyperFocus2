import Domain
import Foundation
import Testing
@testable import Data

struct ReviewPromptRepositoryTests {
    private let defaults = UserDefaults(suiteName: "ReviewPromptRepositoryTests.\(UUID().uuidString)")!

    private func makeRepository() -> ReviewPromptRepository {
        .live(store: ReviewPromptStore(defaults: defaults))
    }

    @Test func 남긴_적이_없으면_빈_기록을_돌려준다() async throws {
        let history = try await makeRepository().fetchReviewPromptHistory().get()

        #expect(history == ReviewPromptHistory())
    }

    @Test func 남긴_기록은_다시_열어도_남아_있다() async throws {
        let history = ReviewPromptHistory(completedSessionCount: 4, lastPromptedVersion: "2.0.0")

        try await makeRepository().updateReviewPromptHistory(history).get()

        // 같은 저장소를 보는 새 Repository로 읽는다.
        #expect(try await makeRepository().fetchReviewPromptHistory().get() == history)
    }

    @Test func 읽지_못하는_값은_없는_것으로_본다() async throws {
        defaults.set(Data("not json".utf8), forKey: "review.promptHistory.v1")

        let history = try await makeRepository().fetchReviewPromptHistory().get()

        #expect(history == ReviewPromptHistory())
    }
}
