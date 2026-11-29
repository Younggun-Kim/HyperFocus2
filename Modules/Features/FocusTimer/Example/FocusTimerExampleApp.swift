import ComposableArchitecture
import Domain
import FocusTimer
import SwiftUI

@main
struct FocusTimerExampleApp: App {
    init() {
        // 예제 앱은 Data를 링크하지 않으므로 Repository의 live 구현이 없다.
        // Repository 포트에 mock을 넣으면 UseCase는 실제 로직(liveValue)대로 동작한다.
        // 실행 인자: `-empty` 기록이 없는 사용자, `-claimable` 되찾을 지난 세션이 있음
        let arguments = ProcessInfo.processInfo.arguments
        prepareDependencies {
            $0.focusSuggestionRepository.fetchGoalSuggestions = {
                try? await Task.sleep(for: .seconds(1))
                return .success(arguments.contains("-empty") ? [] : .example)
            }
            $0.focusSuggestionRepository.fetchDurationSuggestions = {
                try? await Task.sleep(for: .seconds(1))
                return .success(FocusDuration.defaults)
            }
            $0.focusSessionRepository.fetchClaimableSessions = {
                .success(arguments.contains("-claimable") ? [.example] : [])
            }
            $0.focusSessionRepository.claimSession = { _ in .success(()) }
            $0.focusSessionRepository.startSession = { request in
                try? await Task.sleep(for: .seconds(1))
                return .success(
                    FocusSession(
                        id: UUID().uuidString,
                        goal: request.goal,
                        targetDurationSeconds: request.targetDurationSeconds,
                        startedAt: .now
                    )
                )
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            FocusHomeView(
                store: Store(initialState: FocusHomeFeature.State()) {
                    FocusHomeFeature()
                }
            )
        }
    }
}

private extension [FocusGoalSuggestion] {
    static let example: Self = [
        FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500),
        FocusGoalSuggestion(goal: "Writing the weekly report", durationSeconds: 3600),
        FocusGoalSuggestion(goal: "Homework", durationSeconds: 900),
    ]
}

private extension FocusSession {
    static let example = FocusSession(
        id: "claimable-1",
        goal: "Reading",
        targetDurationSeconds: 3600,
        actualDurationSeconds: 2764,
        startedAt: .now.addingTimeInterval(-86_400)
    )
}
