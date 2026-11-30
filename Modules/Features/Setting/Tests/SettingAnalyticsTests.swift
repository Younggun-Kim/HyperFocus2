import Analytics
import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import Setting

/// 보낸 이벤트만 본다. 화면 상태는 각 Feature의 테스트가 본다.
@MainActor
struct SettingAnalyticsTests {
    private let events = LockIsolated<[AnalyticsEvent]>([])

    private func makeStore(profile: Profile? = nil) -> TestStoreOf<SettingFeature> {
        let store = TestStore(initialState: SettingFeature.State(profile: Shared(value: profile))) {
            SettingFeature()
        } withDependencies: { [events] in
            $0.observeSettingUseCase.execute = { AsyncStream { $0.finish() } }
            $0.updateSettingUseCase.execute = { _ in .success(()) }
            $0.logoutUseCase.execute = { .success(()) }
            $0.withdrawUseCase.execute = { .success(()) }
            $0.fetchProfileUseCase.execute = { .failure(.offline) }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off
        return store
    }

    @Test func 화면이_보이면_계정_종류와_함께_남긴다() async {
        let store = makeStore(profile: .mock)

        await store.send(.view(.task))
        await store.finish()

        #expect(events.value == [AnalyticsEvent("view_setting", properties: ["account_status": "user"])])
    }

    @Test func 익명_계정은_guest로_남긴다() async {
        let store = makeStore()

        await store.send(.view(.task))
        await store.finish()

        #expect(events.value == [AnalyticsEvent("view_setting", properties: ["account_status": "guest"])])
    }

    @Test func 기기_설정을_바꾸면_무엇을_어느_쪽으로_바꿨는지_남긴다() async {
        let store = makeStore()

        await store.send(.view(.deviceSettingChanged(type: .haptic, isOn: false)))
        // 이미 그 값이면 바꾼 것이 아니다.
        await store.send(.view(.deviceSettingChanged(type: .haptic, isOn: false)))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("change_app_setting", properties: ["setting_name": "haptic", "is_on": false]),
        ])
    }

    @Test func 로그인_버튼과_로그아웃을_누르면_남긴다() async {
        let store = makeStore()

        await store.send(.view(.appleSignInTapped))
        await store.send(.view(.logoutTapped))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("click_login_start", properties: ["method": "apple"]),
            AnalyticsEvent("click_logout"),
        ])
    }

    @Test(arguments: [(AppleSignInOutcome.linked, ["convert_account"]), (.signedIn, [])])
    func 익명_계정에_연동했을_때만_계정_전환을_남긴다(outcome: AppleSignInOutcome, names: [String]) async {
        let store = makeStore()

        await store.send(.effect(.signInResponse(.success(outcome))))
        await store.finish()

        #expect(events.value.map(\.name) == names)
    }

    @Test func 탈퇴는_누른_것과_확인한_것을_나눠_남긴다() async {
        let store = makeStore()

        await store.send(.view(.withdrawalTapped))
        await store.send(.destination(.presented(.alert(.confirmWithdrawal))))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("click_delete_account", properties: ["step": "attempt"]),
            AnalyticsEvent("click_delete_account", properties: ["step": "confirm"]),
        ])
    }

    @Test func 피드백은_화면을_본_것과_보낸_글의_길이를_남긴다() async {
        let store = TestStore(initialState: FeedbackFeature.State(category: .bugReport, text: "Crash")) {
            FeedbackFeature()
        } withDependencies: { [events] in
            $0.sendFeedbackUseCase.execute = { _, _ in .success(()) }
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.task))
        await store.send(.view(.sendTapped))
        await store.finish()

        #expect(events.value == [
            AnalyticsEvent("view_feedback_sheet"),
            AnalyticsEvent("click_feedback_send", properties: ["category": "bug", "text_length": 5]),
        ])
    }
}
