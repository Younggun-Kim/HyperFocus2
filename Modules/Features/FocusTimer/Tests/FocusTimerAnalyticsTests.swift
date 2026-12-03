import Analytics
import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import FocusTimer

private enum Fixture {
    static let startedAt = Date(timeIntervalSince1970: 1_770_339_600)
    static let reading = FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500)
    static let suggestions = FocusSuggestions(goals: [reading], durations: FocusDuration.defaults)
    /// 5분짜리 세션
    static let session = FocusSession(id: "session-1", goal: "Reading", targetDurationSeconds: 300, startedAt: startedAt)
    static let localSession = FocusSession.local(
        FocusSessionStart(goal: "", targetDurationSeconds: 300),
        uuid: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
        startedAt: startedAt
    )
    static let rest = FocusRest(id: "rest-1", targetDurationSeconds: 300, canExtend: true)
}

/// 보낸 이벤트만 본다. 화면 상태는 각 Feature의 테스트가 본다.
@MainActor
struct FocusTimerAnalyticsTests {
    private let events = LockIsolated<[AnalyticsEvent]>([])
    private let clock = TestClock()

    private var names: [String] { events.value.map(\.name) }

    private func event(_ name: String) -> AnalyticsEvent? {
        events.value.first { $0.name == name }
    }

    // MARK: - 홈

    private func makeHomeStore(
        _ state: FocusHomeFeature.State = .init(),
        start: Result<FocusSession, DomainError> = .success(Fixture.session),
        cleanedUp: FocusSession? = nil
    ) -> TestStoreOf<FocusHomeFeature> {
        let store = TestStore(initialState: state) {
            FocusHomeFeature()
        } withDependencies: { [events] in
            $0.fetchFocusSuggestionsUseCase.execute = { .success(Fixture.suggestions) }
            $0.fetchClaimableSessionsUseCase.execute = { .success([]) }
            $0.observeSettingUseCase.execute = { AsyncStream { $0.finish() } }
            $0.startFocusSessionUseCase.execute = { _ in start.map { StartedFocusSession(session: $0, cleanedUpSession: cleanedUp) } }
            $0.claimFocusSessionUseCase.execute = { id in
                .success(FocusSession(id: id, actualDurationSeconds: 2800, startedAt: Fixture.startedAt))
            }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        return store
    }

    /// 추천을 받아 첫 시간이 골라진 상태
    private var loadedHome: FocusHomeFeature.State {
        var state = FocusHomeFeature.State()
        state.suggestions = Fixture.suggestions
        state.selectedDuration = FocusDuration.defaults[0]
        return state
    }

    @Test(arguments: [
        (FocusHistory.reported(true) as FocusHistory?, "success", true, "server"),
        (.inferred(false), "success", false, "suggestion_type"),
        (nil, "error", false, "unavailable"),
    ])
    func 홈이_보이면_기록이_있는_사용자인지_남긴다(
        history: FocusHistory?,
        loadStatus: String,
        hasHistory: Bool,
        source: String
    ) async {
        let store = makeHomeStore()
        let suggestions = FocusSuggestions(goals: [], durations: FocusDuration.defaults, history: history)

        await store.send(.effect(.suggestionsResponse(.success(suggestions))))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "view_home",
                properties: [
                    "load_status": .string(loadStatus),
                    "has_history": .bool(hasHistory),
                    "history_source": .string(source),
                ]
            ),
        ])
    }

    @Test func 시간_추천을_받지_못해_기본_시간을_쓰면_이유를_남긴다() async {
        let store = makeHomeStore()
        let suggestions = FocusSuggestions(goals: [], durations: FocusDuration.defaults, durationFailure: .offline)

        await store.send(.effect(.suggestionsResponse(.success(suggestions))))
        await store.finish()

        #expect(event("suggestion_times_fallback")?.properties == ["reason": "network"])
    }

    @Test func 아무것도_건드리지_않고_시작하면_누른_것과_시작을_남긴다() async {
        let store = makeHomeStore(loadedHome)

        await store.send(.view(.startTapped))
        await store.finish()

        #expect(names == ["click_start_focus", "start_focus_session"])
        #expect(event("click_start_focus")?.properties == [
            "has_goal_text": false,
            "title_source": "default",
            "time_customized": false,
            "target_duration": 300,
        ])
        #expect(event("start_focus_session")?.properties == [
            "session_id": "session-1",
            "title_source": "default",
            "time_customized": false,
            "session_type": "solo",
            "input_method": "CHIP",
            "target_duration": 300,
        ])
    }

    @Test func 남은_세션을_정리하고_시작하면_정리한_세션의_끝을_먼저_남긴다() async {
        let stale = FocusSession(id: "stale", targetDurationSeconds: 1500, actualDurationSeconds: 420, startedAt: Fixture.startedAt)
        let store = makeHomeStore(loadedHome, cleanedUp: stale)

        await store.send(.view(.startTapped))
        await store.finish()

        #expect(names == ["click_start_focus", "end_focus_session", "start_focus_session"])
        #expect(event("end_focus_session")?.properties == [
            "session_id": "stale",
            "end_reason": "zombie_cleanup",
            "actual_duration": 420,
            "target_duration": 1500,
            "session_type": "solo",
        ])
    }

    @Test func 추천을_고르고_시간을_바꿔_시작하면_그대로_싣는다() async {
        let store = makeHomeStore(loadedHome)

        await store.send(.view(.goalSuggestionTapped(Fixture.reading)))
        await store.send(.view(.durationTapped(FocusDuration.defaults[1])))
        await store.send(.view(.startTapped))
        await store.finish()

        #expect(names == ["input_focus_goal", "select_focus_time", "click_start_focus", "start_focus_session"])
        #expect(event("input_focus_goal")?.properties == ["source": "history_chip"])
        #expect(event("select_focus_time")?.properties == ["duration_seconds": 900])
        #expect(event("start_focus_session")?.properties["title_source"] == "reason_chip")
        #expect(event("start_focus_session")?.properties["time_customized"] == true)
    }

    @Test func 목표를_적은_것은_화면이_보일_때마다_한_번만_남긴다() async {
        let store = makeHomeStore(loadedHome)

        await store.send(.view(.goalChanged("R")))
        await store.send(.view(.goalChanged("Re")))
        await store.finish()
        #expect(names == ["input_focus_goal"])
        #expect(event("input_focus_goal")?.properties == ["source": "typed"])

        await store.send(.view(.task))
        await store.send(.view(.goalChanged("Rea")))
        await store.finish()
        #expect(names.filter { $0 == "input_focus_goal" }.count == 2)
    }

    @Test func 같은_시간을_다시_누르면_남기지_않는다() async {
        let store = makeHomeStore(loadedHome)

        await store.send(.view(.durationTapped(FocusDuration.defaults[0])))
        await store.finish()

        #expect(names.isEmpty)
    }

    @Test func 고른_시간이_없으면_막힌_것을_남긴다() async {
        let store = makeHomeStore()

        await store.send(.view(.startTapped))
        await store.finish()

        #expect(names == ["click_start_focus", "start_focus_blocked"])
        #expect(event("click_start_focus")?.properties["target_duration"] == nil)
        #expect(event("start_focus_blocked")?.properties == ["reason": "no_time_selected", "has_goal_text": false])
    }

    @Test func 추천으로_고른_목표가_너무_길면_막힌_것을_남긴다() async {
        let store = makeHomeStore(loadedHome)
        let tooLong = FocusGoalSuggestion(
            goal: String(repeating: "a", count: FocusSessionStart.maxGoalLength + 1),
            durationSeconds: 300
        )

        await store.send(.view(.goalSuggestionTapped(tooLong)))
        await store.send(.view(.startTapped))
        await store.finish()

        #expect(names == ["input_focus_goal", "click_start_focus", "start_focus_blocked"])
        #expect(event("start_focus_blocked")?.properties == ["reason": "invalid_goal", "has_goal_text": true])
    }

    @Test func 시작에_실패하면_이유를_남긴다() async {
        let store = makeHomeStore(loadedHome, start: .failure(.invalid(statusCode: 400)))

        await store.send(.view(.startTapped))
        await store.finish()

        #expect(names == ["click_start_focus", "start_focus_failed"])
        #expect(event("start_focus_failed")?.properties == ["reason": "http_400", "target_duration": 300])
    }

    @Test func 기기에서_만든_세션은_오프라인으로_남긴다() async {
        let store = makeHomeStore(loadedHome, start: .success(Fixture.localSession))

        await store.send(.view(.startTapped))
        await store.finish()

        #expect(event("start_focus_session")?.properties["is_offline"] == true)
    }

    @Test func 지난_세션을_되찾으면_서버가_남긴_시간을_남긴다() async {
        var state = loadedHome
        state.claimable = FocusSession(id: "claimable-1", actualDurationSeconds: 2764, startedAt: Fixture.startedAt)
        let store = makeHomeStore(state)

        await store.send(.view(.claimSaveTapped))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("claim_past_session", properties: ["session_id": "claimable-1", "actual_duration": 2800]),
        ])
    }

    // MARK: - 집중 화면

    private func makeDetailStore(
        _ state: FocusSessionDetailFeature.State
    ) -> TestStoreOf<FocusSessionDetailFeature> {
        let store = TestStore(initialState: state) {
            FocusSessionDetailFeature()
        } withDependencies: { [events, clock] in
            $0.continuousClock = clock
            $0.date = .constant(Fixture.startedAt)
            $0.stubFocusSessionDetail()
            $0.abandonFocusSessionUseCase.execute = { _, _ in .success(()) }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        return store
    }

    /// `elapsed`초만큼 집중한 상태
    private func detailState(elapsed: Int, isRunning: Bool) -> FocusSessionDetailFeature.State {
        var state = FocusSessionDetailFeature.State(session: Fixture.session)
        state.remainingSeconds = 300 - elapsed
        if isRunning {
            state.endDate = Fixture.startedAt.addingTimeInterval(TimeInterval(300 - elapsed))
        }
        return state
    }

    @Test func 멈추고_다시_시작하면_각각_남기고_다시_시작은_서버가_남긴_시간을_싣는다() async {
        let store = makeDetailStore(detailState(elapsed: 60, isRunning: true))
        store.dependencies.resumeFocusSessionUseCase.execute = { id in
            .success(FocusSession(id: id, actualDurationSeconds: 45, startedAt: Fixture.startedAt))
        }

        await store.send(.view(.pauseTapped))
        await store.send(.view(.pauseTapped))
        await store.send(.view(.playTapped))
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(names == ["session_pause", "session_resume", "session_pause"])
        #expect(event("session_pause")?.properties == ["session_id": "session-1", "elapsed_time": 60, "source": "app"])
        #expect(event("session_resume")?.properties == ["session_id": "session-1", "elapsed_time": 45])
    }

    @Test func 기기에서_만든_세션을_다시_시작하면_0초로_남긴다() async {
        let store = makeDetailStore(detailState(elapsed: 60, isRunning: false))

        await store.send(.view(.playTapped))
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(event("session_resume")?.properties == ["session_id": "session-1", "elapsed_time": 0])
    }

    @Test func 서버에_다시_시작을_알리지_못하면_남기지_않는다() async {
        let store = makeDetailStore(detailState(elapsed: 60, isRunning: false))
        store.dependencies.resumeFocusSessionUseCase.execute = { _ in .failure(.offline) }

        await store.send(.view(.playTapped))
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(event("session_resume") == nil)
    }

    @Test(arguments: [(60, "under_3m"), (200, "over_3m")])
    func 돌던_타이머에서_완료_버튼을_누르면_끝낼지_묻는_알림과_멈춤을_남긴다(elapsed: Int, alertType: String) async {
        let store = makeDetailStore(detailState(elapsed: elapsed, isRunning: true))

        await store.send(.view(.checkTapped))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "view_stop_alert",
                properties: ["session_id": "session-1", "alert_type": .string(alertType), "elapsed_time": .int(elapsed)]
            ),
            AnalyticsEvent(
                "session_pause",
                properties: ["session_id": "session-1", "elapsed_time": .int(elapsed), "source": "app"]
            ),
        ])
    }

    @Test func 멈춘_타이머에서_완료_버튼을_누르면_멈춤을_다시_남기지_않는다() async {
        let store = makeDetailStore(detailState(elapsed: 60, isRunning: false))

        await store.send(.view(.checkTapped))
        await store.finish()

        #expect(names == ["view_stop_alert"])
    }

    @Test(arguments: [(60, "warm_up"), (200, "external")])
    func 그만두면_이유와_세션의_끝을_남긴다(elapsed: Int, reason: String) async {
        let store = makeDetailStore(detailState(elapsed: elapsed, isRunning: false))

        await store.send(.view(.abandonReasonTapped(.interrupted)))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "click_session_discard",
                properties: ["session_id": "session-1", "reason": .string(reason), "elapsed_time": .int(elapsed)]
            ),
            AnalyticsEvent(
                "end_focus_session",
                properties: [
                    "session_id": "session-1",
                    "end_reason": "abandoned_by_user",
                    "actual_duration": .int(elapsed),
                    "target_duration": 300,
                    "session_type": "solo",
                ]
            ),
        ])
    }

    @Test func 저장하기로_하면_완료_시트를_본_것을_남긴다() async {
        var state = detailState(elapsed: 200, isRunning: false)
        state.alert = .wrapUp
        let store = makeDetailStore(state)

        await store.send(.alert(.presented(.saveTapped)))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "view_session_completed_sheet",
                properties: ["session_id": "session-1", "alert_type": "over_3m", "elapsed_time": 200]
            ),
        ])
    }

    @Test func 타이머가_도는_중에_앱을_떠나면_남긴다() async {
        let store = makeDetailStore(detailState(elapsed: 60, isRunning: true))

        await store.send(.view(.sceneBackgrounded))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("session_backgrounded", properties: ["session_id": "session-1", "elapsed_time": 60]),
        ])
    }

    @Test func 만족도는_누를_때마다_남긴다() async {
        let store = makeDetailStore(detailState(elapsed: 300, isRunning: false))

        await store.send(.view(.satisfactionTapped(.hyperfocus)))
        await store.send(.view(.satisfactionTapped(.hyperfocus)))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("click_session_feedback", properties: ["session_id": "session-1", "satisfaction": "hyperfocus"]),
            AnalyticsEvent("click_session_feedback", properties: ["session_id": "session-1", "satisfaction": "hyperfocus"]),
        ])
    }

    @Test func 공유_카드를_꺼내면_세션의_길이를_남긴다() async {
        let store = makeDetailStore(detailState(elapsed: 300, isRunning: false))

        await store.send(.view(.shareTapped))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "share_focus_card",
                properties: [
                    "session_id": "session-1",
                    "actual_duration": 300,
                    "target_duration": 300,
                    "has_goal_text": true,
                ]
            ),
        ])
    }

    @Test func 응원을_보여_주면_남긴다() async {
        let store = makeDetailStore(detailState(elapsed: 60, isRunning: true))

        await store.send(.effect(.milestoneResponse(.success(FocusMilestone(id: "m-1", minute: 1, message: "Go")))))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "view_motivation_toast",
                properties: ["session_id": "session-1", "milestone_minute": 1, "message_id": "m-1"]
            ),
        ])
    }

    // MARK: - 세션을 끝낸 뒤의 물음

    /// 세션을 기록에 남기며 끝내고, 그 뒤에 보낸 이벤트와 사용자 속성을 돌려준다.
    private func finishSession(
        verdict: ReviewPromptDecision.Verdict,
        isReviewRequested: Bool = true,
        permission: NotificationPermissionResult = .decided(isAllowed: true)
    ) async -> (events: [AnalyticsEvent], userProperties: [[String: AnalyticsValue]]) {
        let userProperties = LockIsolated<[[String: AnalyticsValue]]>([])
        var state = detailState(elapsed: 300, isRunning: false)
        state.sheet = .completed
        let store = TestStore(initialState: state) {
            FocusSessionDetailFeature()
        } withDependencies: { [events, clock] in
            $0.continuousClock = clock
            $0.date = .constant(Fixture.startedAt)
            $0.stubFocusSessionDetail()
            $0.completeFocusSessionUseCase.execute = { _, _ in .success(.recorded(accepted: true)) }
            $0.claimReviewPromptUseCase.execute = { _, _ in
                .success(ReviewPromptDecision(verdict: verdict, completedSessionCount: 3))
            }
            $0.systemPrompt = SystemPromptClient(
                requestReview: { isReviewRequested },
                requestNotificationPermission: { onResult in onResult(permission) }
            )
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
            $0.analyticsClient.setUserProperties = { properties in userProperties.withValue { $0.append(properties) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.finishTapped))
        await store.finish()
        return (events.value, userProperties.value)
    }

    @Test(arguments: [(true, "requested"), (false, "no_foreground_scene")])
    func 리뷰를_물으면_청했는지를_남긴다(isRequested: Bool, outcome: String) async {
        let result = await finishSession(verdict: .prompt, isReviewRequested: isRequested)

        #expect(result.events == [
            AnalyticsEvent("request_app_review", properties: ["completed_session_count": 3, "outcome": .string(outcome)]),
        ])
    }

    @Test(arguments: [
        (ReviewPromptDecision.Verdict.notEnoughSessions, "not_enough_completions"),
        (.distracted, "negative_satisfaction"),
        (.alreadyPromptedThisVersion, "already_asked_this_version"),
    ])
    func 리뷰를_묻지_않으면_이유를_남기고_알림_권한을_사용자_속성으로_맞춘다(
        verdict: ReviewPromptDecision.Verdict,
        outcome: String
    ) async {
        let result = await finishSession(verdict: verdict)

        #expect(result.events == [
            AnalyticsEvent("request_app_review", properties: ["completed_session_count": 3, "outcome": .string(outcome)]),
        ])
        // 이미 답한 권한은 이벤트로 남기지 않는다.
        #expect(result.userProperties == [["notification_permission": "allowed"]])
    }

    @Test(arguments: [
        (NotificationPermissionResult.answered(isAllowed: true), "allowed"),
        (.answered(isAllowed: false), "denied"),
        (.failed, "error"),
    ])
    func 알림_권한을_실제로_물었을_때만_이벤트로_남긴다(permission: NotificationPermissionResult, status: String) async {
        let result = await finishSession(verdict: .alreadyPromptedThisVersion, permission: permission)

        #expect(result.events.last == AnalyticsEvent(
            "grant_permission",
            properties: ["type": "notification", "status": .string(status)]
        ))
        #expect(result.userProperties == (permission == .failed ? [] : [["notification_permission": .string(status)]]))
    }

    // MARK: - 휴식

    private func makeRestStore(
        _ state: FocusRestFeature.State,
        start: Result<FocusRest, DomainError> = .success(Fixture.rest),
        skip: Result<Void, DomainError> = .success(())
    ) -> TestStoreOf<FocusRestFeature> {
        let store = TestStore(initialState: state) {
            FocusRestFeature()
        } withDependencies: { [events, clock] in
            $0.continuousClock = clock
            $0.date = .constant(Fixture.startedAt)
            $0.startFocusRestUseCase.execute = { _ in start }
            $0.skipFocusRestUseCase.execute = { _ in skip }
            $0.completeFocusRestUseCase.execute = { _, _ in .success(()) }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        return store
    }

    /// 서버에 남긴 휴식을 60초째 쉬다 멈춘 상태
    private var restState: FocusRestFeature.State {
        var state = FocusRestFeature.State(session: Fixture.session)
        state.hasStarted = true
        state.rest = Fixture.rest
        state.remainingSeconds = 240
        return state
    }

    @Test func 서버가_휴식을_받으면_시작을_한_번_남긴다() async {
        let store = makeRestStore(FocusRestFeature.State(session: Fixture.session))

        await store.send(.view(.task))
        await store.send(.view(.task))
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(events.value == [AnalyticsEvent("start_rest_timer", properties: ["session_id": "session-1"])])
    }

    @Test func 서버가_휴식을_받지_못하면_시작을_남기지_않는다() async {
        let store = makeRestStore(FocusRestFeature.State(session: Fixture.session), start: .failure(.offline))

        await store.send(.view(.task))
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(events.value.isEmpty)
    }

    @Test func 기기에서만_만든_세션의_휴식은_시작을_남기지_않는다() async {
        let store = makeRestStore(FocusRestFeature.State(session: Fixture.localSession))

        await store.send(.view(.task))
        await store.send(.view(.pauseTapped))
        await store.finish()

        #expect(events.value.isEmpty)
    }

    @Test func 휴식을_건너뛰면_끝난_이유를_남긴다() async {
        let store = makeRestStore(restState)

        await store.send(.view(.skipTapped))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "end_rest_timer",
                properties: ["session_id": "session-1", "end_reason": "skipped", "elapsed_time": 60]
            ),
        ])
    }

    @Test func 서버가_건너뛰기를_받지_못하면_끝을_남기지_않는다() async {
        let store = makeRestStore(restState, skip: .failure(.offline))

        await store.send(.view(.skipTapped))
        await store.finish()

        #expect(events.value.isEmpty)
    }

    @Test(arguments: [
        (FocusRestFeature.Alert.resumeFlowTapped, "resume_flow"),
        (.nextTaskTapped, "nextTask"),
    ])
    func 휴식을_끝내면_끝난_이유를_남긴다(button: FocusRestFeature.Alert, reason: String) async {
        var state = restState
        state.alert = .restCompleted(goal: Fixture.session.goal)
        let store = makeRestStore(state)

        await store.send(.alert(.presented(button)))
        await store.finish()

        #expect(event("end_rest_timer")?.properties["end_reason"] == .string(reason))
    }
}
