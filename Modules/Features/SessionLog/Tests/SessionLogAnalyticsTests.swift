import Analytics
import ComposableArchitecture
import Domain
import Foundation
import Testing
@testable import SessionLog

@MainActor
struct SessionLogAnalyticsTests {
    @Test func 빈_화면에서_시작을_누르면_남긴다() async {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: SessionLogHomeFeature.State()) {
            SessionLogHomeFeature()
        } withDependencies: {
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(.view(.startTapped))
        await store.finish()

        #expect(events.value == [AnalyticsEvent("click_log_empty_start")])
    }

    private func viewed(_ result: Result<SessionLogDashboard, DomainError>, action: SessionLogHomeFeature.Action) async -> [AnalyticsEvent] {
        let events = LockIsolated<[AnalyticsEvent]>([])
        let store = TestStore(initialState: SessionLogHomeFeature.State()) {
            SessionLogHomeFeature()
        } withDependencies: {
            $0.fetchSessionLogDashboardUseCase.execute = { result }
            $0.date = .constant(Date(timeIntervalSince1970: 1_770_339_600))
            $0.timeZone = .gmt
            $0.analyticsClient.track = { event in events.withValue { $0.append(event) } }
        }
        store.exhaustivity = .off

        await store.send(action)
        await store.finish()
        return events.value
    }

    @Test func 화면이_보여서_요약을_받으면_오늘의_집중을_남긴다() async {
        let dashboard = SessionLogDashboard(
            isEmpty: false,
            todayFocusSeconds: 5400,
            todaySessionCount: 3,
            comparison: .increase
        )

        let events = await viewed(.success(dashboard), action: .view(.task))

        #expect(events == [
            AnalyticsEvent(
                "view_log_dashboard",
                properties: ["today_focus_seconds": 5400, "today_session_count": 3, "diff_type": "INCREASE"]
            ),
        ])
    }

    @Test func 요약을_받지_못해도_화면을_본_것은_남긴다() async {
        let events = await viewed(.failure(.offline), action: .view(.task))

        #expect(events == [AnalyticsEvent("view_log_dashboard")])
    }

    @Test func 미리_받아_둘_때는_남기지_않는다() async {
        let events = await viewed(.success(SessionLogDashboard(isEmpty: true)), action: .prefetch)

        #expect(events.isEmpty)
    }
}
