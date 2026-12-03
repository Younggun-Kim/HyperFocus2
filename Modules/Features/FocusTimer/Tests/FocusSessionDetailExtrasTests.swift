import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import FocusTimer

private enum Fixture {
    static let startedAt = Date(timeIntervalSince1970: 1_770_339_600)
    /// 5분짜리 세션
    static let session = FocusSession(
        id: "session-1",
        goal: "Reading",
        targetDurationSeconds: 300,
        startedAt: startedAt
    )
}

/// 집중 화면에 붙는 소리, 응원, 완료 시트의 버튼을 본다. 타이머와 끝내기는 `FocusSessionDetailFeatureTests`가 본다.
@MainActor
struct FocusSessionDetailExtrasTests {
    private let now = LockIsolated(Fixture.startedAt)
    /// 오디오 클라이언트가 불린 순서
    private let audio = LockIsolated<[String]>([])

    private func makeStore(
        initialState: FocusSessionDetailFeature.State,
        dependencies: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<FocusSessionDetailFeature> {
        TestStore(initialState: initialState) {
            FocusSessionDetailFeature()
        } withDependencies: { [now, audio] in
            $0.stubFocusSessionDetail()
            $0.continuousClock = TestClock()
            $0.date = DateGenerator { now.value }
            $0.audioPlayer = .recording(to: audio)
            dependencies(&$0)
        }
    }

    /// 타이머가 돌고 있는 상태. `elapsed`초만큼 이미 집중했다.
    private func runningState(elapsed: Int = 0) -> FocusSessionDetailFeature.State {
        var state = pausedState(elapsed: elapsed)
        state.endDate = now.value.addingTimeInterval(TimeInterval(300 - elapsed))
        return state
    }

    /// 타이머가 멈춘 상태. `elapsed`초만큼 이미 집중했다.
    private func pausedState(elapsed: Int = 0) -> FocusSessionDetailFeature.State {
        var session = Fixture.session
        session.actualDurationSeconds = elapsed
        return FocusSessionDetailFeature.State(session: session)
    }

    /// 소리 목록과 파일을 다 받은 상태
    private func withSounds(_ state: FocusSessionDetailFeature.State) -> FocusSessionDetailFeature.State {
        var state = state
        state.sounds = .mock
        state.backgroundSound = .campfire
        state.backgroundSoundFile = FocusSound.campfire.localFile
        state.alarmSound = .beep
        state.alarmSoundFile = FocusSound.beep.localFile
        return state
    }

    // MARK: - 소리 받기

    @Test func 소리_목록을_받으면_쓸_소리를_정하고_파일을_받는다() async {
        let requested = LockIsolated<[String]>([])
        let store = makeStore(initialState: pausedState()) {
            $0.fetchFocusSoundFileUseCase.execute = { sound in
                requested.withValue { $0.append(sound.id) }
                return .success(sound.localFile)
            }
        }
        // 파일 두 개는 동시에 받아서 응답 순서가 정해져 있지 않다. 끝난 상태를 본다.
        store.exhaustivity = .off

        await store.send(.effect(.soundsResponse(.success(.mock))))
        await store.finish()
        await store.skipReceivedActions()

        #expect(store.state.backgroundSound == .campfire)
        #expect(store.state.backgroundSoundFile == FocusSound.campfire.localFile)
        #expect(store.state.alarmSound == .beep)
        #expect(store.state.alarmSoundFile == FocusSound.beep.localFile)
        #expect(requested.value.sorted() == ["beep", "campfire"])
        // 타이머가 멈춰 있으면 파일을 받아도 틀지 않는다.
        #expect(!audio.value.contains { $0.hasPrefix("playBackground") })
    }

    @Test func 타이머가_도는_중에_파일을_받으면_바로_튼다() async {
        var state = runningState()
        state.backgroundSound = .campfire
        let store = makeStore(initialState: state)

        await store.send(.effect(.soundFileResponse(.campfire, .success(FocusSound.campfire.localFile)))) {
            $0.backgroundSoundFile = FocusSound.campfire.localFile
        }
        await store.finish()

        #expect(audio.value == ["playBackground:campfire.mp3"])
    }

    @Test func 받는_동안_다른_소리를_골랐으면_먼저_받은_파일은_버린다() async {
        var state = runningState()
        state.backgroundSound = .rain
        let store = makeStore(initialState: state)

        await store.send(.effect(.soundFileResponse(.campfire, .success(FocusSound.campfire.localFile))))
        await store.finish()

        #expect(audio.value.isEmpty)
    }

    @Test func 소리_목록을_받지_못하면_알린다() async {
        let store = makeStore(initialState: pausedState())

        await store.send(.effect(.soundsResponse(.failure(.offline)))) {
            $0.toast = "Couldn't load sounds. Check your connection."
        }
    }

    // MARK: - 배경음 켜고 끄기

    @Test func 타이머를_시작하면_배경음을_틀고_멈추면_끈다() async {
        let store = makeStore(initialState: withSounds(pausedState()))

        await store.send(.view(.playTapped)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        await store.finish()

        #expect(audio.value.last == "stopBackground")
    }

    @Test func 소리_버튼을_누르면_배경음을_끄고_다시_누르면_튼다() async {
        let store = makeStore(initialState: withSounds(runningState()))

        await store.send(.view(.soundTapped)) {
            $0.isBackgroundSoundOn = false
        }
        await store.finish()
        #expect(audio.value == ["stopBackground"])

        await store.send(.view(.soundTapped)) {
            $0.isBackgroundSoundOn = true
        }
        await store.finish()
        #expect(audio.value == ["stopBackground", "playBackground:campfire.mp3"])
    }

    @Test func 설정에서_소리를_껐으면_버튼을_눌러도_켜지_않고_이유를_알린다() async {
        var state = withSounds(runningState())
        state.setting.soundEnabled = false
        let store = makeStore(initialState: state)

        await store.send(.view(.soundTapped)) {
            $0.toast = "Sound is off in Settings. Turn it on to hear this."
        }
        #expect(audio.value.isEmpty)
    }

    @Test func 설정에서_소리를_끄면_틀던_배경음을_멈춘다() async {
        let store = makeStore(initialState: withSounds(runningState()))
        var setting = AppSetting.default
        setting.soundEnabled = false

        await store.send(.effect(.settingChanged(setting))) {
            $0.setting = setting
        }
        await store.finish()

        #expect(audio.value == ["stopBackground"])
        #expect(!store.state.isBackgroundSoundAudible)
    }

    @Test func 재생에_실패하면_알린다() async {
        struct PlaybackError: Error {}
        let store = makeStore(initialState: withSounds(pausedState())) {
            $0.audioPlayer.playBackground = { _ in throw PlaybackError() }
        }

        await store.send(.view(.playTapped)) {
            $0.endDate = Fixture.startedAt.addingTimeInterval(300)
        }
        await store.receive(\.effect.soundPlaybackFailed) {
            $0.toast = "Couldn't play that sound."
        }
        await store.send(.view(.pauseTapped)) {
            $0.endDate = nil
        }
        await store.finish()
    }

    // MARK: - 소리 고르기

    @Test func 소리_이름을_누르면_고르는_시트를_띄운다() async {
        let store = makeStore(initialState: withSounds(pausedState()))

        await store.send(.view(.soundPickerTapped)) {
            $0.sheet = .soundPicker
        }
    }

    @Test func 목록을_받지_못한_채로_시트를_열면_다시_받는다() async {
        let store = makeStore(initialState: pausedState()) {
            $0.fetchFocusSoundsUseCase.execute = { .success(FocusSounds(backgrounds: [], alarms: [])) }
        }

        await store.send(.view(.soundPickerTapped)) {
            $0.sheet = .soundPicker
        }
        await store.receive(\.effect.soundsResponse) {
            $0.sounds = FocusSounds(backgrounds: [], alarms: [])
        }
    }

    @Test func 다른_배경음을_고르면_남겨_두고_새_파일을_받아_튼다() async {
        let remembered = LockIsolated<[String]>([])
        var state = withSounds(runningState())
        state.sheet = .soundPicker
        let store = makeStore(initialState: state) {
            $0.selectFocusSoundUseCase.execute = { sound in
                remembered.withValue { $0.append(sound.id) }
                return .success(())
            }
            $0.fetchFocusSoundFileUseCase.execute = { .success($0.localFile) }
        }

        await store.send(.view(.backgroundSoundTapped(.rain))) {
            $0.sheet = nil
            $0.backgroundSound = .rain
            $0.backgroundSoundFile = nil
        }
        await store.receive(\.effect.soundFileResponse) {
            $0.backgroundSoundFile = FocusSound.rain.localFile
        }
        await store.finish()

        #expect(remembered.value == ["rain"])
        #expect(audio.value.last == "playBackground:rain.mp3")
    }

    @Test func 배경음_없음을_고르면_끄고_고른_소리는_남겨_둔다() async {
        var state = withSounds(runningState())
        state.sheet = .soundPicker
        let store = makeStore(initialState: state)

        await store.send(.view(.backgroundSoundTapped(nil))) {
            $0.sheet = nil
            $0.isBackgroundSoundOn = false
        }
        await store.finish()

        #expect(audio.value == ["stopBackground"])
        #expect(store.state.backgroundSound == .campfire)
    }

    @Test func 설정에서_소리를_껐으면_배경음을_골라도_바꾸지_않고_이유를_알린다() async {
        var state = withSounds(runningState())
        state.setting.soundEnabled = false
        state.sheet = .soundPicker
        let store = makeStore(initialState: state)

        await store.send(.view(.backgroundSoundTapped(.rain))) {
            $0.sheet = nil
            $0.toast = "Sound is off in Settings. Turn it on to hear this."
        }
    }

    @Test func 알람을_고르면_남겨_두고_새_파일을_받는다() async {
        let remembered = LockIsolated<[String]>([])
        var state = withSounds(pausedState())
        state.sheet = .soundPicker
        let store = makeStore(initialState: state) {
            $0.selectFocusSoundUseCase.execute = { sound in
                remembered.withValue { $0.append(sound.id) }
                return .success(())
            }
            $0.fetchFocusSoundFileUseCase.execute = { .success($0.localFile) }
        }

        await store.send(.view(.alarmSoundTapped(.bell))) {
            $0.sheet = nil
            $0.alarmSound = .bell
            $0.alarmSoundFile = nil
        }
        await store.receive(\.effect.soundFileResponse) {
            $0.alarmSoundFile = FocusSound.bell.localFile
        }
        await store.finish()

        #expect(remembered.value == ["bell"])
    }

    // MARK: - 알람

    @Test func 시간이_다_되면_배경음을_멈추고_알람을_울린다() async {
        let store = makeStore(initialState: withSounds(runningState()))

        now.withValue { $0.addTimeInterval(300) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)
        await store.finish()

        #expect(audio.value == ["stopBackground", "playAlarm:beep.mp3"])
    }

    @Test func 설정에서_알람을_껐으면_시간이_다_돼도_울리지_않는다() async {
        var state = withSounds(runningState())
        state.setting.alarmEnabled = false
        let store = makeStore(initialState: state)

        now.withValue { $0.addTimeInterval(300) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 0
            $0.endDate = nil
            $0.sheet = .completed
            $0.hasReportedTimerFinish = true
        }
        await store.receive(\.effect.timerFinishReportResponse)
        await store.finish()

        #expect(audio.value == ["stopBackground"])
    }

    @Test func 세션을_끝내면_소리를_모두_멈춘다() async {
        var state = withSounds(pausedState(elapsed: 300))
        state.sheet = .completed
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, _ in .success(.savedOnDevice) }
        }

        await store.send(.view(.finishTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        await store.receive(\.delegate.completed, .savedOnDevice)

        #expect(audio.value == ["stopAll"])
    }

    // MARK: - 응원

    @Test func 정해_둔_분에_닿으면_응원을_받아_보여_준다() async {
        let requested = LockIsolated<[Int]>([])
        let store = makeStore(initialState: runningState(elapsed: 59)) {
            $0.fetchFocusMilestoneUseCase.execute = { _, minute in
                requested.withValue { $0.append(minute) }
                return .success(FocusMilestone(id: "1m", minute: minute, message: "Engine's warming up!"))
            }
        }

        now.withValue { $0.addTimeInterval(1) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 240
            $0.shownMilestoneMinutes = [1]
        }
        await store.receive(\.effect.milestoneResponse) {
            $0.milestone = "Engine's warming up!"
        }
        // 같은 분 안에서는 다시 받지 않는다.
        now.withValue { $0.addTimeInterval(1) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 239
        }
        await store.send(.view(.milestoneDismissed)) {
            $0.milestone = nil
        }

        #expect(requested.value == [1])
    }

    @Test func 정해_두지_않은_분에는_응원을_받지_않는다() async {
        let store = makeStore(initialState: runningState(elapsed: 119))

        now.withValue { $0.addTimeInterval(1) }
        await store.send(.effect(.timerTicked)) {
            $0.remainingSeconds = 180
        }
    }

    @Test func 이어받은_세션은_이미_지난_분의_응원을_다시_보여_주지_않는다() {
        var session = Fixture.session
        session.actualDurationSeconds = 200

        let state = FocusSessionDetailFeature.State(session: session)

        #expect(state.shownMilestoneMinutes == [1, 3])
    }

    @Test func 응원을_받지_못해도_알리지_않는다() async {
        let store = makeStore(initialState: runningState(elapsed: 60))

        await store.send(.effect(.milestoneResponse(.failure(.offline))))
    }

    // MARK: - 완료 시트

    @Test func 휴식을_고르면_세션을_기록에_남기고_휴식을_알린다() async {
        let received = LockIsolated<FocusSessionCompletion?>(nil)
        var state = pausedState(elapsed: 300)
        state.sheet = .completed
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, completion in
                received.setValue(completion)
                return .success(.recorded(accepted: true))
            }
        }

        await store.send(.view(.restTapped)) {
            $0.isEnding = true
            $0.sheet = nil
        }
        await store.receive(\.effect.completeResponse)
        await store.receive(\.delegate.restRequested)

        #expect(received.value == FocusSessionCompletion(actualDurationSeconds: 300, kind: .timerFinished))
    }

    @Test func 피드백을_누르면_시트를_닫고_부모에게_알리고_돌아오면_다시_띄운다() async {
        var state = pausedState(elapsed: 300)
        state.sheet = .completed
        let store = makeStore(initialState: state)

        await store.send(.view(.feedbackTapped)) {
            $0.sheet = nil
        }
        await store.receive(\.delegate.feedbackRequested)

        await store.send(.feedbackEnded(sent: true)) {
            $0.sheet = .completed
            $0.toast = "Message received! Thanks. 💌"
        }
    }

    @Test func 피드백을_보내지_않고_닫으면_알림_없이_시트만_다시_띄운다() async {
        let store = makeStore(initialState: pausedState(elapsed: 300))

        await store.send(.feedbackEnded(sent: false)) {
            $0.sheet = .completed
        }
    }

    // MARK: - 리뷰와 알림 권한

    /// 세션을 끝내고 시스템에 무엇을 물었는지 돌려준다.
    private func promptsAfterFinishing(
        outcome: FocusCompletionOutcome,
        satisfaction: FocusSatisfaction? = nil,
        reviewTurn: Bool
    ) async -> (prompts: [String], claimed: [FocusSatisfaction?]) {
        let prompts = LockIsolated<[String]>([])
        let claimed = LockIsolated<[FocusSatisfaction?]>([])
        var state = pausedState(elapsed: 300)
        state.sheet = .completed
        state.satisfaction = satisfaction
        let store = makeStore(initialState: state) {
            $0.completeFocusSessionUseCase.execute = { _, _ in .success(outcome) }
            $0.claimReviewPromptUseCase.execute = { satisfaction, _ in
                claimed.withValue { $0.append(satisfaction) }
                return .success(
                    ReviewPromptDecision(
                        verdict: reviewTurn ? .prompt : .alreadyPromptedThisVersion,
                        completedSessionCount: 1
                    )
                )
            }
            $0.systemPrompt = SystemPromptClient(
                requestReview: {
                    prompts.withValue { $0.append("review") }
                    return true
                },
                requestNotificationPermission: { _ in prompts.withValue { $0.append("notification") } }
            )
        }
        store.exhaustivity = .off

        await store.send(.view(.finishTapped))
        await store.receive(\.delegate.completed)
        return (prompts.value, claimed.value)
    }

    @Test func 리뷰를_물을_차례면_리뷰만_묻는다() async {
        let result = await promptsAfterFinishing(outcome: .recorded(accepted: true), satisfaction: .good, reviewTurn: true)

        #expect(result.prompts == ["review"])
        #expect(result.claimed == [.good])
    }

    @Test func 리뷰를_물을_차례가_아니면_알림_권한을_묻는다() async {
        let result = await promptsAfterFinishing(outcome: .recorded(accepted: true), reviewTurn: false)

        #expect(result.prompts == ["notification"])
    }

    @Test func 서버가_완료로_인정하지_않은_세션은_세지_않고_아무것도_묻지_않는다() async {
        let result = await promptsAfterFinishing(outcome: .recorded(accepted: false), reviewTurn: true)

        #expect(result.prompts.isEmpty)
        #expect(result.claimed.isEmpty)
    }

    @Test func 기기에만_남은_세션은_세지_않고_아무것도_묻지_않는다() async {
        let result = await promptsAfterFinishing(outcome: .savedOnDevice, reviewTurn: true)

        #expect(result.prompts.isEmpty)
        #expect(result.claimed.isEmpty)
    }
}
