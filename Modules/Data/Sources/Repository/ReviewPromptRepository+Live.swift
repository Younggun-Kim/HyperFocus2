import Dependencies
import Domain

extension ReviewPromptRepository: @retroactive DependencyKey {
    public static let liveValue = live(store: ReviewPromptStore())

    /// 테스트가 따로 만든 저장소를 넣을 수 있도록 인자로 받는다.
    static func live(store: ReviewPromptStore) -> Self {
        Self(
            fetchReviewPromptHistory: {
                let record = store.load()
                return .success(
                    ReviewPromptHistory(
                        completedSessionCount: record.completedSessionCount,
                        lastPromptedVersion: record.lastPromptedVersion
                    )
                )
            },
            updateReviewPromptHistory: { history in
                store.save(
                    ReviewPromptStore.Record(
                        completedSessionCount: history.completedSessionCount,
                        lastPromptedVersion: history.lastPromptedVersion
                    )
                )
                return .success(())
            }
        )
    }
}
