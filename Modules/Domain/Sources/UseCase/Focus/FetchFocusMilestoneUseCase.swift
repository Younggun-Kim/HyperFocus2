import Dependencies
import DependenciesMacros

@DependencyClient
public struct FetchFocusMilestoneUseCase: Sendable {
    public var execute:
        @Sendable (
            _ sessionID: FocusSession.ID,
            _ minute: Int
        ) async -> Result<FocusMilestone, DomainError> = { _, _ in .failure(.unknown) }
}

extension DependencyValues {
    public var fetchFocusMilestoneUseCase: FetchFocusMilestoneUseCase {
        get { self[FetchFocusMilestoneUseCase.self] }
        set { self[FetchFocusMilestoneUseCase.self] = newValue }
    }
}

extension FetchFocusMilestoneUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: { sessionID, minute in
            @Dependency(\.focusSessionRepository) var repository
            return await repository.fetchMilestone(sessionID, minute)
        }
    )
    public static let testValue = Self()
}
