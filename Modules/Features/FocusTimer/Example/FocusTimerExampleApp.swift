import ComposableArchitecture
import Domain
import FocusTimer
import SwiftUI

@main
struct FocusTimerExampleApp: App {
    init() {
        // 예제 앱은 Data를 링크하지 않으므로 Repository의 live 구현이 없다.
        // Repository 포트에 mock을 넣으면 UseCase는 실제 로직(liveValue)대로 동작한다.
        // 실행 인자: `-empty` 기록이 없는 사용자, `-claimable` 되찾을 지난 세션이 있음,
        // `-detail` 집중 화면부터 시작(10초짜리 세션), `-rest` 휴식 화면부터 시작
        let arguments = ProcessInfo.processInfo.arguments
        prepareDependencies {
            $0.focusSuggestionRepository.fetchGoalSuggestions = {
                try? await Task.sleep(for: .seconds(1))
                let isEmpty = arguments.contains("-empty")
                return .success(FocusGoalSuggestions(goals: isEmpty ? [] : .example, history: .reported(!isEmpty)))
            }
            $0.focusSuggestionRepository.fetchDurationSuggestions = {
                try? await Task.sleep(for: .seconds(1))
                return .success(FocusDuration.defaults)
            }
            $0.focusSessionRepository.fetchClaimableSessions = {
                .success(arguments.contains("-claimable") ? [.example] : [])
            }
            $0.focusSessionRepository.claimSession = { _ in .success(.example) }
            $0.focusSessionRepository.pauseSession = { _ in .success(()) }
            $0.focusSessionRepository.resumeSession = { _ in .success(nil) }
            $0.focusSessionRepository.recordProgress = { _, _ in .success(()) }
            $0.focusSessionRepository.changeSessionTarget = { _, _ in .success(()) }
            $0.focusSessionRepository.completeSession = { _, _, _ in
                try? await Task.sleep(for: .seconds(1))
                return .success(.recorded(accepted: true))
            }
            $0.focusSessionRepository.abandonSession = { _, _, _ in .success(()) }
            $0.focusSessionRepository.fetchMilestone = { _, minute in
                .success(FocusMilestone(id: "example-\(minute)", minute: minute, message: "Engine's warming up!"))
            }
            $0.settingRepository.observeSetting = { AsyncStream { $0.yield(.default) } }
            $0.focusSoundRepository.fetchSounds = { .success(.example) }
            $0.focusSoundRepository.fetchSoundSelection = { .success(FocusSoundSelection()) }
            $0.focusSoundRepository.selectSound = { _ in .success(()) }
            $0.focusSoundRepository.fetchLastUsedBackgroundID = { .success(nil) }
            $0.focusSoundRepository.recordUsedBackground = { _ in .success(()) }
            // 예제 앱에는 소리 파일이 없다. 목록과 고르기만 볼 수 있다.
            $0.focusSoundRepository.fetchSoundFile = { _ in .failure(.notFound) }
            $0.focusRestRepository.startRest = { _, seconds in
                .success(FocusRest(id: "rest-1", targetDurationSeconds: seconds, canExtend: true))
            }
            $0.focusRestRepository.skipRest = { _ in .success(()) }
            $0.focusRestRepository.completeRest = { _, _ in .success(()) }
            $0.focusRestRepository.extendRest = { _ in
                .success(FocusRestExtension(targetDurationSeconds: 600, canExtend: false))
            }
            $0.reviewPromptRepository.fetchReviewPromptHistory = { .success(ReviewPromptHistory()) }
            $0.reviewPromptRepository.updateReviewPromptHistory = { _ in .success(()) }
            $0.focusSessionRepository.startSession = { request, _ in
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
            if ProcessInfo.processInfo.arguments.contains("-detail") {
                FocusSessionDetailView(
                    store: Store(initialState: FocusSessionDetailFeature.State(session: .running)) {
                        FocusSessionDetailFeature()
                    }
                )
            } else if ProcessInfo.processInfo.arguments.contains("-rest") {
                FocusRestView(
                    store: Store(initialState: FocusRestFeature.State(session: .running)) {
                        FocusRestFeature()
                    }
                )
            } else {
                FocusHomeView(
                    store: Store(initialState: FocusHomeFeature.State()) {
                        FocusHomeFeature()
                    }
                )
            }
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

private extension FocusSoundCatalog {
    static let example = FocusSoundCatalog(
        backgrounds: [
            FocusSound(
                id: "campfire",
                name: "Campfire",
                detail: "Relaxing campfire sounds for focus",
                kind: .background,
                filePath: "/sounds/campfire.mp3"
            ),
            FocusSound(id: "rain", name: "Rain", kind: .background, filePath: "/sounds/rain.mp3"),
        ],
        alarms: [FocusSound(id: "lets-go", name: "Let's Go", kind: .alarm, filePath: "/sounds/lets-go.mp3")]
    )
}

private extension FocusSession {
    static let running = FocusSession(id: "running-1", goal: "Reading", targetDurationSeconds: 10, startedAt: .now)
    static let example = FocusSession(
        id: "claimable-1",
        goal: "Reading",
        targetDurationSeconds: 3600,
        actualDurationSeconds: 2764,
        startedAt: .now.addingTimeInterval(-86_400)
    )
}
