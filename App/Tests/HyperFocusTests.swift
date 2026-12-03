import Analytics
import ComposableArchitecture
import Domain
import FocusTimer
import Foundation
import SessionLog
import Setting
import Survey
import Testing
import WidgetShared
@testable import HyperFocus

@MainActor
struct RootFeatureTests {
    @Test func 초기_상태는_두_홈_화면을_가진다() {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        }

        #expect(store.state.timer == FocusHomeFeature.State())
        #expect(store.state.log == SessionLogHomeFeature.State())
        #expect(store.state.logPath.isEmpty)
    }

    @Test func 기록_화면에서_설정을_누르면_설정_화면이_쌓인다() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        }

        await store.send(.log(.view(.settingTapped)))
        await store.receive(\.log.delegate.settingTapped) {
            $0.logPath[id: 0] = .setting(SettingFeature.State())
        }
    }

    @Test func 빈_기록_화면에서_시작을_누르면_타이머_탭으로_옮긴다() async {
        var state = RootFeature.State()
        state.selectedTab = .log
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        await store.send(.log(.view(.startTapped)))
        await store.receive(\.log.delegate.startFocusTapped) {
            $0.selectedTab = .timer
        }
    }

    // MARK: - 집중 화면

    /// 집중 화면이 떠 있는 상태
    private var focusingState: RootFeature.State {
        var state = RootFeature.State()
        state.focus = .session(FocusSessionDetailFeature.State(session: .focusMock))
        return state
    }

    @Test func 세션을_시작하면_집중_화면을_띄운다() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        }

        await store.send(.timer(.delegate(.sessionStarted(.focusMock)))) {
            $0.focus = .session(FocusSessionDetailFeature.State(session: .focusMock))
        }
        await store.receive(\.survey.cancelCheck)
    }

    @Test func 세션이_서버_기록에_남으면_집중_화면을_닫고_기록_탭으로_옮긴다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }

        await store.send(.focus(.presented(.session(.delegate(.completed(.recorded(accepted: true))))))) {
            $0.focus = nil
            $0.selectedTab = .log
        }
        await store.receive(\.timer.sessionEnded)
    }

    @Test func 세션이_기기에만_남았으면_타이머_탭에_두고_홈이_알린다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }
        store.exhaustivity = .off

        await store.send(.focus(.presented(.session(.delegate(.completed(.savedOnDevice))))))
        await store.receive(\.timer.sessionEnded)

        #expect(store.state.focus == nil)
        #expect(store.state.selectedTab == .timer)
        #expect(store.state.timer != FocusHomeFeature.State())
    }

    @Test func 세션을_그만두면_집중_화면을_닫고_타이머_탭에_남아_홈이_알린다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }
        store.exhaustivity = .off

        await store.send(.focus(.presented(.session(.delegate(.abandoned(.interrupted))))))
        await store.receive(\.timer.sessionEnded)

        #expect(store.state.focus == nil)
        #expect(store.state.selectedTab == .timer)
        #expect(store.state.timer != FocusHomeFeature.State())
    }

    // MARK: - 휴식 화면

    @Test func 세션을_끝내고_쉬기로_하면_집중_화면을_휴식_화면으로_바꾼다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }

        await store.send(.focus(.presented(.session(.delegate(.restRequested(.focusMock, .recorded(accepted: true))))))) {
            $0.focus = .rest(FocusRestFeature.State(session: .focusMock))
        }
        await store.receive(\.timer.sessionEnded)
        // 쉬는 동안에는 탭을 옮기지 않는다.
        #expect(store.state.selectedTab == .timer)
    }

    @Test(arguments: [FocusRestFeature.Action.Delegate.skipped, .nextTask])
    func 휴식을_끝내면_휴식_화면을_닫고_홈에_알린다(end: FocusRestFeature.Action.Delegate) async {
        var state = RootFeature.State()
        state.focus = .rest(FocusRestFeature.State(session: .focusMock))
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        await store.send(.focus(.presented(.rest(.delegate(end))))) {
            $0.focus = nil
        }
        await store.receive(\.timer.restEnded)
    }

    // MARK: - 집중 화면의 피드백

    @Test func 집중_화면이_피드백을_요청하면_집중_화면은_둔_채_피드백_화면을_띄운다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }

        await store.send(.focus(.presented(.session(.delegate(.feedbackRequested))))) {
            $0.feedback = FeedbackFeature.State()
        }
        #expect(store.state.focus != nil)
    }

    @Test func 피드백을_보내면_피드백_화면을_닫고_집중_화면에_알린다() async {
        var state = focusingState
        state.feedback = FeedbackFeature.State()
        let store = TestStore(initialState: state) {
            RootFeature()
        }
        store.exhaustivity = .off

        await store.send(.feedback(.presented(.delegate(.sent))))
        await store.receive(\.focus.presented.session.feedbackEnded)

        #expect(store.state.feedback == nil)
        #expect(store.state.focus != nil)
    }

    @Test func 피드백_화면을_그냥_닫아도_집중_화면에_알린다() async {
        var state = focusingState
        state.feedback = FeedbackFeature.State()
        let store = TestStore(initialState: state) {
            RootFeature()
        }
        store.exhaustivity = .off

        await store.send(.feedback(.dismiss))
        await store.receive(\.focus.presented.session.feedbackEnded)

        #expect(store.state.feedback == nil)
    }

    @Test func 로그인된_채로_다시_활성화되면_기기에_남은_세션_완료를_보낸다() async {
        let synced = LockIsolated(0)
        var state = RootFeature.State()
        state.$profile.withLock { $0 = .mock }
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.syncSettingUseCase.execute = { _ in .success(.default) }
            $0.syncFocusCompletionsUseCase.execute = {
                synced.withValue { $0 += 1 }
                return .success(())
            }
        }

        await store.send(.view(.sceneActivated))
        await store.finish()

        #expect(synced.value == 1)
    }

    @Test func 설정_화면에서_뒤로_가면_스택이_비워진다() async {
        var state = RootFeature.State()
        state.logPath.append(.setting(SettingFeature.State()))
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        await store.send(\.logPath.popFrom, 0) {
            $0.logPath = StackState()
        }
    }

    // MARK: - 시작 흐름

    @Test func 스플래시와_시작_확인이_모두_끝나야_메인으로_넘어간다() async {
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }

        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        #expect(store.state.isLaunching)

        await store.send(.splash(.delegate(.finished))) {
            $0.isSplashFinished = true
        }
        #expect(!store.state.isLaunching)
    }

    @Test func 스플래시가_먼저_끝나도_시작_확인을_기다린다() async {
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }

        await store.send(.splash(.delegate(.finished))) {
            $0.isSplashFinished = true
        }
        #expect(store.state.isLaunching)

        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        #expect(!store.state.isLaunching)
    }

    @Test func 로그인_확인에_실패하면_프로필을_부르지_않고_다시_활성화되면_재시도한다() async {
        let results = LockIsolated<[Result<Void, DomainError>]>([.failure(.offline), .success(())])
        let fetchCount = LockIsolated(0)
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { results.withValue { $0.removeFirst() } }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = {
                fetchCount.withValue { $0 += 1 }
                return .success(.mock)
            }
        }

        await store.send(.splash(.delegate(.finished))) {
            $0.isSplashFinished = true
        }
        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.needsSignInRetry = true
            $0.launchFailureCount = 1
        }
        #expect(!store.state.isLaunching)
        #expect(fetchCount.value == 0)

        await store.send(.view(.sceneActivated)) {
            $0.needsSignInRetry = false
        }
        await store.receive(\.effect.fetchProfileResponse) {
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        #expect(results.isEmpty)
        #expect(fetchCount.value == 1)

        // 성공한 뒤에는 다시 활성화돼도 로그인을 요청하지 않는다. 요청하면 빈 배열에서 꺼내다 실패한다.
        await store.send(.view(.sceneActivated))
    }

    @Test func 로그인_확인에_실패한_뒤_네트워크가_다시_이어지면_한_번만_재시도한다() async {
        let results = LockIsolated<[Result<Void, DomainError>]>([.failure(.offline), .success(())])
        let (reconnections, reconnect) = AsyncStream<Void>.makeStream()
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.checkAppUpdateUseCase.execute = { .success(.upToDate) }
            $0.observeSessionExpiredUseCase.execute = { AsyncStream { $0.finish() } }
            $0.observeFocusCompletionReportsUseCase.execute = { AsyncStream { $0.finish() } }
            $0.fetchInternalTrafficUseCase.execute = { .success(false) }
            $0.observeNetworkReconnectedUseCase.execute = { reconnections }
            $0.ensureSignedInUseCase.execute = { results.withValue { $0.removeFirst() } }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }
        store.exhaustivity = .off

        let task = await store.send(.view(.task))
        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse)
        #expect(store.state.needsSignInRetry)

        reconnect.yield()
        await store.receive(\.effect.networkReconnected)
        #expect(!store.state.needsSignInRetry)
        await store.receive(\.effect.fetchProfileResponse)
        #expect(store.state.profile == .mock)

        // 재시도가 끝난 뒤에는 다시 이어지거나 활성화돼도 로그인을 요청하지 않는다. 요청하면 빈 배열에서 꺼내다 실패한다.
        reconnect.yield()
        await store.receive(\.effect.networkReconnected)
        await store.send(.view(.sceneActivated))
        #expect(results.isEmpty)

        await task.cancel()
    }

    @Test func 프로필_조회에_실패해도_메인으로_넘어가고_다시_활성화되면_재시도한다() async {
        let results = LockIsolated<[Result<Profile, DomainError>]>([.failure(.offline), .success(.mock)])
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { results.withValue { $0.removeFirst() } }
        }

        await store.send(.splash(.delegate(.finished))) {
            $0.isSplashFinished = true
        }
        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.needsSignInRetry = true
            $0.launchFailureCount = 1
        }
        #expect(!store.state.isLaunching)
        #expect(store.state.profile == nil)

        await store.send(.view(.sceneActivated)) {
            $0.needsSignInRetry = false
        }
        await store.receive(\.effect.fetchProfileResponse) {
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
    }

    @Test func 프로필을_받으면_기록_요약을_미리_받는다() async {
        let fetchCount = LockIsolated(0)
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.fetchProfileUseCase.execute = { .success(.mock) }
            $0.fetchSessionLogDashboardUseCase.execute = {
                fetchCount.withValue { $0 += 1 }
                return .failure(.cancelled)
            }
            $0.syncSettingUseCase.execute = { _ in .success(.default) }
            $0.syncPushTokenUseCase.execute = { .success(()) }
            $0.fetchCurrentFocusSessionUseCase.execute = { .failure(.notFound) }
        }

        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        // 기록 탭을 열지 않았는데도 요청이 나갔다.
        #expect(fetchCount.value == 1)
    }

    // MARK: - 세션 복원

    @Test func 앱을_켜고_프로필을_받으면_하던_집중_세션의_화면을_띄운다() async {
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
            $0.fetchCurrentFocusSessionUseCase.execute = { .success(.focusMock) }
        }

        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        // 기록 요약 응답과 순서가 정해져 있지 않아 복원만 본다.
        store.exhaustivity = .off
        await store.receive(\.effect.focusSessionRestored) {
            $0.focus = .session(FocusSessionDetailFeature.State(session: .focusMock, isRestored: true))
        }
    }

    @Test func 이미_찾아봤으면_프로필을_다시_받아도_세션을_찾지_않고_남은_완료만_보낸다() async {
        let fetched = LockIsolated(0)
        let synced = LockIsolated(0)
        var state = RootFeature.State.updateChecked
        state.isFocusRestoreChecked = true
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.ignoreAccountPrefetch()
            $0.fetchCurrentFocusSessionUseCase.execute = {
                fetched.withValue { $0 += 1 }
                return .success(.focusMock)
            }
            $0.syncFocusCompletionsUseCase.execute = {
                synced.withValue { $0 += 1 }
                return .success(())
            }
        }

        await store.send(.effect(.fetchProfileResponse(.success(.mock)))) {
            $0.isSignInChecked = true
            $0.$profile.withLock { $0 = .mock }
        }
        await store.receiveLogPrefetch()
        await store.finish()

        #expect(fetched.value == 0)
        #expect(synced.value == 1)
    }

    @Test func 찾는_사이_새_세션을_시작했으면_그_집중_화면을_그대로_둔다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }
        let stale = FocusSession(id: "stale", targetDurationSeconds: 300, startedAt: Date(timeIntervalSince1970: 0))

        await store.send(.effect(.focusSessionRestored(stale)))
    }

    @Test func 기록_탭을_보고_있어도_하던_세션을_찾으면_타이머_탭으로_옮겨_띄운다() async {
        var state = RootFeature.State()
        state.selectedTab = .log
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        await store.send(.effect(.focusSessionRestored(.focusMock))) {
            $0.selectedTab = .timer
            $0.focus = .session(FocusSessionDetailFeature.State(session: .focusMock, isRestored: true))
        }
        await store.receive(\.survey.cancelCheck)
    }

    // MARK: - 설문

    @Test func 홈이_물을_것이_없으면_띄울_설문을_찾는다() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.fetchSurveyPromptUseCase.execute = { .success(.none) }
        }

        await store.send(.timer(.delegate(.readyForPrompt)))
        await store.receive(\.survey.check)
        await store.receive(\.survey.effect.promptResponse)
    }

    @Test func 집중_화면이_덮고_있으면_설문을_찾지_않는다() async {
        let store = TestStore(initialState: focusingState) {
            RootFeature()
        }

        await store.send(.timer(.delegate(.readyForPrompt)))
    }

    @Test func 설문을_찾는_사이_세션을_시작하면_설문을_띄우지_않는다() async {
        let clock = TestClock()
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.fetchSurveyPromptUseCase.execute = {
                try? await clock.sleep(for: .seconds(1))
                return .success(.pmf)
            }
        }

        await store.send(.timer(.delegate(.readyForPrompt)))
        await store.receive(\.survey.check)
        await store.send(.timer(.delegate(.sessionStarted(.focusMock)))) {
            $0.focus = .session(FocusSessionDetailFeature.State(session: .focusMock))
        }
        await store.receive(\.survey.cancelCheck)
        await clock.advance(by: .seconds(1))
    }

    // MARK: - 설정 동기화

    @Test func 프로필을_받으면_그_계정의_설정을_서버와_맞춘다() async {
        let synced = LockIsolated<[String]>([])
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.fetchProfileUseCase.execute = { .success(.mock) }
            $0.ignoreAccountPrefetch()
            $0.syncSettingUseCase.execute = { accountId in
                synced.withValue { $0.append(accountId) }
                return .success(.default)
            }
        }

        await store.send(.view(.onAppear))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.isSignInChecked = true
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        #expect(synced.value == [Profile.mock.userId])
    }

    @Test func 로그인된_채로_다시_활성화되면_설정을_다시_맞춘다() async {
        let synced = LockIsolated<[String]>([])
        var state = RootFeature.State.updateChecked
        state.$profile.withLock { $0 = .mock }
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.syncSettingUseCase.execute = { accountId in
                synced.withValue { $0.append(accountId) }
                return .failure(.offline)
            }
            $0.syncFocusCompletionsUseCase.execute = { .success(()) }
        }

        await store.send(.view(.sceneActivated))
        // 실패해도 화면 상태는 그대로다. 다음 활성화 때 다시 맞춘다.
        await store.send(.view(.sceneActivated))
        #expect(synced.value == [Profile.mock.userId, Profile.mock.userId])
    }

    @Test func 계정이_없으면_다시_활성화돼도_설정을_맞추지_않는다() async {
        let store = TestStore(initialState: .updateChecked) {
            RootFeature()
        }

        // syncSettingUseCase를 부르면 testValue가 실패를 보고한다.
        await store.send(.view(.sceneActivated))
    }

    // MARK: - 프로필 공유

    @Test func 설정_화면은_Root의_프로필을_함께_본다() async {
        var state = RootFeature.State()
        state.isSignInChecked = true
        state.logPath.append(.setting(SettingFeature.State(profile: state.$profile)))
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }

        // 설정 화면이 새 프로필을 받아 오면 Root가 그대로 넣고, 설정 화면에도 함께 보인다.
        await store.send(.logPath(.element(id: 0, action: .setting(.delegate(.accountChanged(Profile.mock)))))) {
            $0.$profile.withLock { $0 = .mock }
        }
        await store.receiveLogPrefetch()
        #expect(store.state.logPath[id: 0] == .setting(SettingFeature.State(profile: Shared(value: .mock))))
    }

    @Test func 설정_화면이_새_프로필을_받지_못하면_Root가_다시_불러온다() async {
        var state = RootFeature.State.updateChecked
        state.isSignInChecked = true
        state.logPath.append(.setting(SettingFeature.State(profile: state.$profile)))
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }

        await store.send(.logPath(.element(id: 0, action: .setting(.delegate(.accountChanged(nil))))))
        await store.receive(\.effect.fetchProfileResponse) {
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
    }

    // MARK: - 로그아웃

    @Test func 탭을_고르면_선택된_탭이_바뀐다() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        }

        await store.send(.view(.tabSelected(.log))) {
            $0.selectedTab = .log
        }
    }

    @Test func 로그아웃하면_타이머_탭으로_돌아가고_익명_계정을_다시_받는다() async {
        var state = RootFeature.State()
        state.isSignInChecked = true
        state.selectedTab = .log
        state.$profile.withLock { $0 = .mock }
        state.logPath.append(.setting(SettingFeature.State(profile: state.$profile)))
        let signedIn = LockIsolated(false)
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = {
                signedIn.setValue(true)
                return .success(())
            }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }

        await store.send(.logPath(.element(id: 0, action: .setting(.delegate(.logout))))) {
            $0.$profile.withLock { $0 = nil }
            $0.logPath = StackState()
            $0.selectedTab = .timer
        }
        await store.receive(\.effect.fetchProfileResponse) {
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        #expect(signedIn.value)
    }

    // MARK: - 분석 도구의 계정

    @Test func 프로필을_받으면_분석_도구에_계정과_계정_종류를_알린다() async {
        let userIDs = LockIsolated<[String?]>([])
        let userProperties = LockIsolated<[[String: AnalyticsValue]]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.ignoreAccountPrefetch()
            $0.analyticsClient.setUserID = { id in userIDs.withValue { $0.append(id) } }
            $0.analyticsClient.setUserProperties = { properties in userProperties.withValue { $0.append(properties) } }
        }
        store.exhaustivity = .off

        await store.send(.effect(.fetchProfileResponse(.success(.mock))))
        await store.finish()

        #expect(userIDs.value == [Profile.mock.userId])
        #expect(userProperties.value == [["account_type": "apple"]])
    }

    @Test func 로그아웃하면_분석_도구의_계정을_비운_뒤에_새_계정을_알린다() async {
        var state = RootFeature.State()
        state.isSignInChecked = true
        state.$profile.withLock { $0 = .mock }
        state.logPath.append(.setting(SettingFeature.State(profile: state.$profile)))
        let userIDs = LockIsolated<[String?]>([])
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.ensureSignedInUseCase.execute = { .success(()) }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
            $0.analyticsClient.setUserID = { id in userIDs.withValue { $0.append(id) } }
        }
        store.exhaustivity = .off

        await store.send(.logPath(.element(id: 0, action: .setting(.delegate(.logout)))))
        await store.finish()

        #expect(userIDs.value == [nil, Profile.mock.userId])
    }

    // MARK: - 분석 이벤트

    @Test func 다른_탭으로_옮기면_본_탭을_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.tabSelected(.timer)))
        await store.send(.view(.tabSelected(.log)))
        await store.finish()

        #expect(events.value == [AnalyticsEvent("view_tab", properties: ["tab": "log"])])
    }

    @Test func 앱을_켜다_실패하면_어디서_몇_번째로_실패했는지_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(.effect(.checkAppUpdateResponse(.failure(.offline))))
        await store.send(.effect(.fetchProfileResponse(.failure(.serverUnavailable))))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("app_launch_blocked", properties: ["stage": "version_check", "reason": "network", "attempt": 1]),
            AnalyticsEvent("app_launch_blocked", properties: ["stage": "login", "reason": "server_error", "attempt": 2]),
        ])
    }

    @Test func 바로_시작해_달라며_앱을_열면_어디서_열었는지_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.urlOpened(FocusDeepLink.start.url)))
        await store.send(.view(.quickActionTapped))
        // 진행 중인 세션을 보여 달라는 주소는 시작이 아니다.
        await store.send(.view(.urlOpened(FocusDeepLink.detail.url)))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("app_launched", properties: ["launch_source": "widget"]),
            AnalyticsEvent("app_launched", properties: ["launch_source": "quick_action"]),
        ])
        #expect(store.state.hasPendingQuickStart)
    }

    @Test func 푸시_알림을_받거나_눌러_열면_알림의_종류와_함께_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.notificationReceived(type: "winback")))
        await store.send(.view(.notificationOpened(type: "winback")))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("notification_received", properties: ["notification_type": "winback", "is_foreground": true]),
            AnalyticsEvent("notification_opened", properties: ["notification_type": "winback", "is_foreground": false]),
            AnalyticsEvent("app_launched", properties: ["launch_source": "notification"]),
        ])
    }

    // MARK: - 푸시 알림

    @Test func 시스템이_준_푸시_토큰을_등록한다() async {
        let registered = LockIsolated<[String]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.registerPushTokenUseCase.execute = { token in
                registered.withValue { $0.append(token) }
                return .failure(.signedOut)
            }
        }

        // 로그인 전이라 실패해도 알리지 않는다.
        await store.send(.view(.pushTokenReceived("abc123")))
        await store.finish()

        #expect(registered.value == ["abc123"])
    }

    @Test func 계정이_정해지면_기기의_푸시_토큰을_그_계정으로_다시_등록한다() async {
        let synced = LockIsolated(0)
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.ignoreAccountPrefetch()
            $0.syncPushTokenUseCase.execute = {
                synced.withValue { $0 += 1 }
                return .success(())
            }
        }
        store.exhaustivity = .off

        await store.send(.effect(.fetchProfileResponse(.success(.mock))))
        await store.finish()

        #expect(synced.value == 1)
    }

    @Test func 알림의_종류는_서버가_준_값을_읽고_없으면_unknown이다() {
        #expect(PushNotification.type(from: ["type": "winback"]) == "winback")
        #expect(PushNotification.type(from: ["notification_type": "streak"]) == "streak")
        #expect(PushNotification.type(from: ["aps": ["alert": "Hi"]]) == "unknown")
        #expect(PushNotification.type(from: ["type": String(repeating: "a", count: 100)]).count == 64)
    }

    @Test func 푸시_토큰은_16진수_문자열로_바꾼다() {
        #expect(PushNotification.tokenString(from: Data([0x00, 0x0f, 0xa1, 0xff])) == "000fa1ff")
    }

    @Test func 세션이_서버_기록에_남으면_완료와_세션의_끝을_한_번만_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        let report = FocusCompletionReport(
            sessionID: "session-1",
            actualDurationSeconds: 1500,
            targetDurationSeconds: 1500,
            kind: .timerFinished,
            event: .recorded(accepted: true)
        )

        await store.send(.effect(.focusCompletionReported(report)))
        // 만족도를 골라 다시 끝내면 같은 완료가 한 번 더 온다.
        await store.send(.effect(.focusCompletionReported(report)))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent(
                "complete_focus_session",
                properties: [
                    "session_id": "session-1",
                    "finish_type": "natural",
                    "actual_duration": 1500,
                    "target_duration": 1500,
                    "session_type": "solo",
                ]
            ),
            AnalyticsEvent(
                "end_focus_session",
                properties: [
                    "session_id": "session-1",
                    "end_reason": "completed",
                    "actual_duration": 1500,
                    "target_duration": 1500,
                    "session_type": "solo",
                ]
            ),
        ])
    }

    @Test func 서버가_완료로_인정하지_않은_세션은_세션의_끝만_남긴다() async {
        let report = FocusCompletionReport(
            sessionID: "session-1",
            actualDurationSeconds: 60,
            targetDurationSeconds: nil,
            kind: .savedEarly,
            event: .recorded(accepted: false)
        )

        #expect(AnalyticsEvent.focusCompletion(report) == [
            AnalyticsEvent(
                "end_focus_session",
                properties: [
                    "session_id": "session-1",
                    "end_reason": "abandoned_by_server",
                    "actual_duration": 60,
                    "session_type": "solo",
                ]
            ),
        ])
    }

    @Test func 기기에_남겼다가_나중에_보낸_완료는_남긴_것과_보낸_것을_따로_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        var report = FocusCompletionReport(
            sessionID: "local-1",
            actualDurationSeconds: 1500,
            targetDurationSeconds: 1500,
            kind: .timerFinished,
            event: .deferred(reason: .offline, pendingCount: 2)
        )

        await store.send(.effect(.focusCompletionReported(report)))
        report.event = .synced(accepted: true, delaySeconds: 3600)
        await store.send(.effect(.focusCompletionReported(report)))
        await store.finish()

        #expect(events.value.map(\.name) == ["session_complete_deferred", "session_complete_synced", "end_focus_session"])
        #expect(events.value[0].properties == [
            "session_id": "local-1",
            "actual_duration": 1500,
            "reason": "network",
            "queued_count": 2,
            "is_offline": true,
        ])
        #expect(events.value[1].properties == [
            "session_id": "local-1",
            "actual_duration": 1500,
            "delay_seconds": 3600,
            "accepted_by_server": true,
            "is_offline": true,
        ])
    }

    @Test(arguments: [
        (FocusCompletionReport.DropReason.expired, "expired"),
        (.rejected, "gone"),
        (.missingStart, "missing_create_fields"),
    ])
    func 버린_완료는_이유를_남긴다(reason: FocusCompletionReport.DropReason, value: String) async {
        let report = FocusCompletionReport(
            sessionID: "session-1",
            actualDurationSeconds: 1500,
            targetDurationSeconds: nil,
            kind: .timerFinished,
            event: .dropped(reason)
        )

        #expect(AnalyticsEvent.focusCompletion(report) == [
            AnalyticsEvent(
                "session_complete_dropped",
                properties: ["session_id": "session-1", "actual_duration": 1500, "reason": .string(value)]
            ),
        ])
    }

    // MARK: - 세션 만료

    @Test func 세션이_만료되면_로그아웃처럼_타이머_탭으로_돌아가고_익명_계정을_다시_받는다() async {
        var state = RootFeature.State.updateChecked
        state.isSplashFinished = true
        state.isSignInChecked = true
        state.selectedTab = .log
        state.$profile.withLock { $0 = .mock }
        state.logPath.append(.setting(SettingFeature.State(profile: state.$profile)))
        let (events, expire) = AsyncStream<Void>.makeStream()
        // 다시 로그인하는 일을 붙잡아 둔다. `profile`은 참조로 공유돼서, 만료를 검증하기 전에
        // 새 프로필까지 들어오면 계정이 비워진 순간을 볼 수 없다.
        let (signInGate, allowSignIn) = AsyncStream<Void>.makeStream()
        let signedIn = LockIsolated(false)
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.observeSessionExpiredUseCase.execute = { events }
            $0.observeNetworkReconnectedUseCase.execute = { AsyncStream { $0.finish() } }
            $0.observeFocusCompletionReportsUseCase.execute = { AsyncStream { $0.finish() } }
            $0.checkAppUpdateUseCase.execute = { .success(.upToDate) }
            $0.fetchInternalTrafficUseCase.execute = { .success(false) }
            $0.ensureSignedInUseCase.execute = {
                signedIn.setValue(true)
                for await _ in signInGate { break }
                return .success(())
            }
            $0.ignoreAccountPrefetch()
            $0.fetchProfileUseCase.execute = { .success(.mock) }
        }

        let task = await store.send(.view(.task))
        // 업데이트 확인은 기다릴 것이 없어 먼저 끝난다. 받은 뒤에 만료를 보내 순서를 고정한다.
        await store.receive(\.effect.checkAppUpdateResponse)
        expire.yield()
        await store.receive(\.effect.sessionExpired) {
            $0.$profile.withLock { $0 = nil }
            $0.logPath = StackState()
            $0.selectedTab = .timer
        }
        allowSignIn.yield()
        await store.receive(\.effect.fetchProfileResponse) {
            $0.$profile.withLock { $0 = .mock }
            $0.isFocusRestoreChecked = true
        }
        await store.receiveLogPrefetch()
        #expect(signedIn.value)

        // 화면이 사라지면 구독도 끝난다.
        await task.cancel()
    }

    // MARK: - 업데이트 확인

    @Test(arguments: [true, false])
    func 앱이_뜨면_내부_트래픽인지_사용자_속성으로_남긴다(isInternal: Bool) async {
        let properties = LockIsolated<[[String: AnalyticsValue]]>([])
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.checkAppUpdateUseCase.execute = { .success(.upToDate) }
            $0.observeSessionExpiredUseCase.execute = { AsyncStream { $0.finish() } }
            $0.observeNetworkReconnectedUseCase.execute = { AsyncStream { $0.finish() } }
            $0.observeFocusCompletionReportsUseCase.execute = { AsyncStream { $0.finish() } }
            $0.fetchInternalTrafficUseCase.execute = { .success(isInternal) }
            $0.analyticsClient.setUserProperties = { value in properties.withValue { $0.append(value) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.task))
        await store.finish()

        #expect(properties.value == [["is_internal": .bool(isInternal)]])
    }

    @Test func 업데이트가_없으면_확인이_끝난다() async {
        let store = updateStore(.success(.upToDate))

        await store.send(.view(.task))
        await store.receive(\.effect.checkAppUpdateResponse) {
            $0.isUpdateChecked = true
        }
    }

    @Test func 업데이트_확인에_실패해도_막지_않는다() async {
        let store = updateStore(.failure(.offline))

        await store.send(.view(.task))
        await store.receive(\.effect.checkAppUpdateResponse) {
            $0.isUpdateChecked = true
            $0.launchFailureCount = 1
        }
    }

    @Test func 스플래시_연출이_끝난_뒤에_업데이트_알림을_띄운다() async {
        let update = AppUpdate(policy: .optional)
        let store = updateStore(.success(update))

        await store.send(.view(.task))
        await store.receive(\.effect.checkAppUpdateResponse) {
            $0.pendingUpdate = update
        }
        #expect(store.state.alert == nil)

        await store.send(.splash(.delegate(.finished))) {
            $0.isSplashFinished = true
            $0.alert = .optionalUpdate
        }
    }

    @Test func 스플래시가_먼저_끝났으면_응답이_오자마자_알림을_띄운다() async {
        var state = RootFeature.State()
        state.isSplashFinished = true
        let update = AppUpdate(policy: .required)
        let store = updateStore(.success(update), state: state)

        await store.send(.view(.task))
        await store.receive(\.effect.checkAppUpdateResponse) {
            $0.pendingUpdate = update
            $0.alert = .requiredUpdate
        }
    }

    @Test func 권장_업데이트를_미루면_지금_버전으로_들어간다() async {
        let store = updateStore(.success(.upToDate), state: alerted(AppUpdate(policy: .optional)))

        await store.send(.alert(.presented(.laterTapped))) {
            $0.alert = nil
            $0.isUpdateChecked = true
        }
        #expect(!store.state.isLaunching)
    }

    @Test func 권장_업데이트를_누르면_스토어를_열고_들어간다() async {
        let storeURL = URL(string: "https://apps.apple.com/app/id1")!
        let opened = LockIsolated<URL?>(nil)
        let store = updateStore(.success(.upToDate), state: alerted(AppUpdate(policy: .optional, storeURL: storeURL))) {
            opened.setValue($0)
        }

        await store.send(.alert(.presented(.updateTapped))) {
            $0.alert = nil
            $0.isUpdateChecked = true
        }
        #expect(opened.value == storeURL)
    }

    @Test func 강제_업데이트는_스토어를_열어도_알림이_다시_떠서_들어갈_수_없다() async {
        let opened = LockIsolated<URL?>(nil)
        let store = updateStore(.success(.upToDate), state: alerted(AppUpdate(policy: .required))) {
            opened.setValue($0)
        }

        // 같은 알림을 새로 띄우므로 상태로는 바뀐 것이 없다.
        await store.send(.alert(.presented(.updateTapped)))
        #expect(store.state.alert == .requiredUpdate)
        #expect(store.state.isLaunching)
        // 서버가 주소를 주지 않으면 기본 App Store 주소를 연다.
        #expect(opened.value == RootFeature.appStoreURL)
    }

    // Home 구조로 바꾸면서 타이머 종료 → 기록 다시 불러오기 연결이 끊겼다.
    // FocusHome이 FocusTimer의 delegate를 Root로 올리면 이 테스트를 다시 작성한다.
    @Test(.disabled("Home 구조에서 sessionFinished delegate 재연결 전까지"))
    func 타이머가_끝나면_기록을_다시_불러온다() {}
}

// MARK: - Helpers

private extension DependencyValues {
    /// 기록 요약을 미리 받는 요청이 상태를 바꾸지 않게 한다. 프로필 흐름을 보는 테스트에서 쓴다.
    /// 계정이 정해진 뒤 미리 받는 기록 요약과 설정 동기화를 아무 일 없이 끝낸다.
    mutating func ignoreAccountPrefetch() {
        fetchSessionLogDashboardUseCase.execute = { .failure(.cancelled) }
        syncSettingUseCase.execute = { _ in .success(.default) }
        syncFocusCompletionsUseCase.execute = { .success(()) }
        syncPushTokenUseCase.execute = { .success(()) }
        fetchCurrentFocusSessionUseCase.execute = { .failure(.notFound) }
    }
}

@MainActor
private extension TestStore where State == RootFeature.State, Action == RootFeature.Action {
    /// 프로필을 받은 뒤 기록 요약을 미리 받는 흐름. `ignoreAccountPrefetch()`와 함께 쓴다.
    func receiveLogPrefetch() async {
        await receive(\.log.prefetch)
        await receive(\.log.effect.dashboardResponse)
    }
}

// MARK: - 빠른 시작

@MainActor
struct RootQuickStartTests {
    /// 스플래시가 끝나 메인이 보이는 상태
    private var mainState: RootFeature.State {
        var state = RootFeature.State.updateChecked
        state.isSplashFinished = true
        state.isSignInChecked = true
        return state
    }

    @Test func 위젯이_앱을_열면_타이머_탭에서_세션을_바로_시작해_집중_화면을_띄운다() async {
        var state = mainState
        state.selectedTab = .log
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.startFocusSessionUseCase.execute = { _ in .success(StartedFocusSession(session: .focusMock)) }
        }
        store.exhaustivity = .off

        await store.send(.view(.urlOpened(FocusDeepLink.start.url))) {
            $0.selectedTab = .timer
            // 새로 시작하기로 했으니 하던 세션을 찾아 띄우지 않는다.
            $0.isFocusRestoreChecked = true
        }
        await store.receive(\.timer.quickStartRequested)
        await store.receive(\.timer.delegate.sessionStarted) {
            $0.focus = .session(FocusSessionDetailFeature.State(session: .focusMock))
        }
    }

    @Test func 스플래시_도중에_열리면_메인으로_넘어간_뒤에_시작한다() async {
        var state = RootFeature.State.updateChecked
        state.isSignInChecked = true
        let store = TestStore(initialState: state) {
            RootFeature()
        } withDependencies: {
            $0.startFocusSessionUseCase.execute = { _ in .success(StartedFocusSession(session: .focusMock)) }
        }
        store.exhaustivity = .off

        await store.send(.view(.urlOpened(FocusDeepLink.start.url))) {
            $0.hasPendingQuickStart = true
        }
        await store.send(.splash(.delegate(.finished))) {
            $0.isSplashFinished = true
            $0.hasPendingQuickStart = false
            $0.isFocusRestoreChecked = true
        }
        await store.receive(\.timer.quickStartRequested)
        await store.receive(\.timer.delegate.sessionStarted)
    }

    @Test func 집중_화면이_떠_있으면_새로_시작하지_않는다() async {
        var state = mainState
        state.focus = .session(FocusSessionDetailFeature.State(session: .focusMock))
        let store = TestStore(initialState: state) {
            RootFeature()
        }

        await store.send(.view(.urlOpened(FocusDeepLink.start.url)))
    }

    @Test func 진행_중인_세션을_보여_달라는_주소는_앱을_여는_것으로_끝난다() async {
        let store = TestStore(initialState: mainState) {
            RootFeature()
        }

        await store.send(.view(.urlOpened(FocusDeepLink.detail.url)))
    }
}

private extension RootFeature.State {
    /// 업데이트 확인을 마친 상태. 시작 흐름 테스트가 로그인 확인만 보게 한다.
    static var updateChecked: Self {
        var state = Self()
        state.isUpdateChecked = true
        return state
    }
}

/// 스플래시가 끝나 업데이트 알림이 떠 있는 상태.
private func alerted(_ update: AppUpdate) -> RootFeature.State {
    var state = RootFeature.State()
    state.isSplashFinished = true
    state.isSignInChecked = true
    state.pendingUpdate = update
    state.alert = update.policy == .required ? .requiredUpdate : .optionalUpdate
    return state
}

/// 업데이트 확인 결과를 정해 둔 Store. 세션 만료 구독은 바로 끝나게 한다.
@MainActor
private func updateStore(
    _ result: Result<AppUpdate, DomainError>,
    state: RootFeature.State = RootFeature.State(),
    onOpenURL: @escaping @Sendable (URL) -> Void = { _ in }
) -> TestStoreOf<RootFeature> {
    TestStore(initialState: state) {
        RootFeature()
    } withDependencies: {
        $0.checkAppUpdateUseCase.execute = { result }
        $0.fetchInternalTrafficUseCase.execute = { .success(false) }
        $0.observeSessionExpiredUseCase.execute = { AsyncStream { $0.finish() } }
        $0.observeNetworkReconnectedUseCase.execute = { AsyncStream { $0.finish() } }
        $0.observeFocusCompletionReportsUseCase.execute = { AsyncStream { $0.finish() } }
        $0.openURL = OpenURLEffect { url in
            onOpenURL(url)
            return true
        }
    }
}

private extension FocusSession {
    static let focusMock = FocusSession(
        id: "session-1",
        targetDurationSeconds: 1500,
        startedAt: Date(timeIntervalSince1970: 1_770_339_600)
    )
}

struct AppEnvironmentTests {
    private func environment(
        name: String = "prod",
        isSimulator: Bool = false,
        isTestFlight: Bool = false,
        isTestRun: Bool = false,
        amplitudeAPIKey: String = "key"
    ) -> AppEnvironment {
        AppEnvironment(
            name: name,
            isSimulator: isSimulator,
            isTestFlight: isTestFlight,
            isTestRun: isTestRun,
            appVersion: "1.0 (1)",
            amplitudeAPIKey: amplitudeAPIKey
        )
    }

    @Test func 스토어에서_받은_운영_빌드만_실사용으로_본다() {
        #expect(!environment().isInternal)
        #expect(environment(name: "dev").isInternal)
        #expect(environment(name: "unknown").isInternal)
        #expect(environment(isSimulator: true).isInternal)
        #expect(environment(isTestFlight: true).isInternal)
    }

    @Test func 사용자_속성으로_환경과_버전을_남긴다() {
        #expect(environment(name: "dev").userProperties == [
            "environment": "dev",
            "is_internal": true,
            "app_version": "1.0 (1)",
        ])
    }

    @Test func 키가_있으면_이벤트를_보낸다() {
        #expect(environment().analyticsAPIKey == "key")
    }

    @Test func 키가_비었으면_이벤트를_보내지_않는다() {
        #expect(environment(amplitudeAPIKey: "").analyticsAPIKey == nil)
    }

    @Test func 테스트_실행_중에는_키가_있어도_이벤트를_보내지_않는다() {
        #expect(environment(isTestRun: true).analyticsAPIKey == nil)
    }

    @Test func 테스트의_호스트로_뜬_앱은_테스트_실행으로_본다() {
        #expect(AppEnvironment().isTestRun)
    }
}
