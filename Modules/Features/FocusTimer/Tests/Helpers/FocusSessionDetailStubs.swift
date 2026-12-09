import ComposableArchitecture
import Domain
import Foundation
import WidgetShared
@testable import FocusTimer

extension DependencyValues {
    /// 집중 화면이 쓰는 의존성을 아무 일도 하지 않는 값으로 채운다. 테스트는 보려는 것만 덮어쓴다.
    /// 설정은 보내지 않고 끝나고, 소리 목록은 취소된 것으로 끝나 상태를 바꾸지 않는다.
    mutating func stubFocusSessionDetail() {
        recordFocusProgressUseCase.execute = { _, _ in .success(()) }
        pauseFocusSessionUseCase.execute = { _ in .success(()) }
        resumeFocusSessionUseCase.execute = { _ in .success(nil) }
        changeFocusTargetUseCase.execute = { _, _ in .success(()) }
        // 시간이 다 되면 알아서 보내는 완주 보고. 기록에 남지 않은 것으로 끝나 상태를 바꾸지 않는다.
        completeFocusSessionUseCase.execute = { _, _ in .failure(.cancelled) }
        observeSettingUseCase.execute = { AsyncStream { $0.finish() } }
        fetchFocusSoundsUseCase.execute = { .failure(.cancelled) }
        fetchFocusSoundFileUseCase.execute = { _ in .failure(.unknown) }
        selectFocusSoundUseCase.execute = { _ in .success(()) }
        fetchFocusMilestoneUseCase.execute = { _, _ in .failure(.unknown) }
        claimReviewPromptUseCase.execute = { _, _ in
            .success(ReviewPromptDecision(verdict: .alreadyPromptedThisVersion, completedSessionCount: 1))
        }
        audioPlayer = AudioPlayerClient(playBackground: { _ in }, stopBackground: {}, playAlarm: { _ in }, stopAll: {})
        systemPrompt = SystemPromptClient(requestReview: { true }, requestNotificationPermission: { _ in })
    }
}

extension AudioPlayerClient {
    /// 불린 순서대로 `events`에 남긴다.
    static func recording(to events: LockIsolated<[String]>) -> Self {
        Self(
            playBackground: { file in events.withValue { $0.append("playBackground:\(file.lastPathComponent)") } },
            stopBackground: { events.withValue { $0.append("stopBackground") } },
            playAlarm: { file in events.withValue { $0.append("playAlarm:\(file.lastPathComponent)") } },
            stopAll: { events.withValue { $0.append("stopAll") } }
        )
    }
}

extension FocusWidgetClient {
    /// 알린 상태를 순서대로 `states`에 남긴다.
    static func recording(to states: LockIsolated<[FocusWidgetState]>) -> Self {
        Self(
            update: { state in states.withValue { $0.append(state) } },
            rememberQuickStart: { _ in },
            quickStart: { FocusQuickStart() }
        )
    }
}

extension FocusSound {
    static let campfire = FocusSound(id: "campfire", name: "Campfire", kind: .background, filePath: "/files/campfire.mp3")
    static let rain = FocusSound(id: "rain", name: "Rain", kind: .background, filePath: "/files/rain.mp3")
    static let beep = FocusSound(id: "beep", name: "Beep", kind: .alarm, filePath: "/files/beep.mp3")
    static let bell = FocusSound(id: "bell", name: "Bell", kind: .alarm, filePath: "/files/bell.mp3")

    /// 기기에 받았다고 치는 파일 위치
    var localFile: URL { URL(filePath: "/cache/\(id).mp3") }
}

extension FocusSounds {
    static let mock = FocusSounds(
        backgrounds: [.campfire, .rain],
        alarms: [.beep, .bell],
        selectedBackground: .campfire,
        selectedAlarm: .beep
    )
}
