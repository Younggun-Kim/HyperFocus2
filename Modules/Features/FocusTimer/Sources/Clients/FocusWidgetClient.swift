import ActivityKit
import ComposableArchitecture
import Foundation
import WidgetKit
import WidgetShared

/// 앱 밖에 보이는 세션 상태(홈 화면 위젯, Live Activity)를 맞춘다.
@DependencyClient
struct FocusWidgetClient: Sendable {
    /// 위젯과 Live Activity를 지금 상태로 바꾼다.
    var update: @Sendable (_ state: FocusWidgetState) async -> Void
    /// 위젯에서 바로 시작할 때 쓸 값을 남긴다.
    var rememberQuickStart: @Sendable (_ quickStart: FocusQuickStart) async -> Void
    /// 남긴 값이 없으면 기본값을 돌려준다.
    var quickStart: @Sendable () async -> FocusQuickStart = { FocusQuickStart() }
}

extension DependencyValues {
    var focusWidget: FocusWidgetClient {
        get { self[FocusWidgetClient.self] }
        set { self[FocusWidgetClient.self] = newValue }
    }
}

extension FocusWidgetClient: DependencyKey {
    static let liveValue: Self = {
        let store = FocusWidgetStore.shared
        let liveActivity = FocusLiveActivityUpdater()
        return Self(
            update: { state in
                store.save(state)
                WidgetCenter.shared.reloadAllTimelines()
                await liveActivity.update(state)
            },
            rememberQuickStart: { quickStart in
                store.save(quickStart)
                WidgetCenter.shared.reloadAllTimelines()
            },
            quickStart: { store.quickStart }
        )
    }()
    /// 아무 일도 하지 않는다. 화면 상태를 바꾸지 않는 표시라, 부르는 테스트마다 채우게 하지 않는다.
    /// 무엇을 알렸는지 보려는 테스트만 덮어쓴다.
    static let testValue = previewValue
    static let previewValue = Self(update: { _ in }, rememberQuickStart: { _ in }, quickStart: { FocusQuickStart() })
}

/// Live Activity를 하나만 띄워 두고 상태에 맞춘다. 요청이 겹쳐도 온 순서대로 처리한다.
private actor FocusLiveActivityUpdater {
    func update(_ state: FocusWidgetState) async {
        switch state {
        case let .countingDown(session, endDate):
            let remainingSeconds = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
            await show(session, .init(endDate: endDate, remainingSeconds: remainingSeconds, isPaused: false))
        case let .paused(session, remainingSeconds):
            let endDate = Date.now.addingTimeInterval(TimeInterval(remainingSeconds))
            await show(session, .init(endDate: endDate, remainingSeconds: remainingSeconds, isPaused: true))
        case .ready, .completed:
            await endAll()
        }
    }

    private func show(_ session: FocusWidgetSession, _ state: FocusActivityAttributes.ContentState) async {
        // 돌고 있을 때만 끝나는 시각이 지나면 낡은 것으로 표시한다. 멈춘 세션은 낡지 않는다.
        let content = ActivityContent(state: state, staleDate: state.isPaused ? nil : state.endDate)
        let activities = Activity<FocusActivityAttributes>.activities
        // 다른 세션의 것이 남아 있으면 끝내고 새로 띄운다.
        for activity in activities where activity.attributes.session != session {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        if let activity = activities.first(where: { $0.attributes.session == session }) {
            await activity.update(content)
            return
        }
        // 사용자가 Live Activity를 꺼 두었으면 띄우지 않는다. 띄우지 못해도 타이머에는 영향이 없다.
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: FocusActivityAttributes(session: session), content: content)
    }

    private func endAll() async {
        for activity in Activity<FocusActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
