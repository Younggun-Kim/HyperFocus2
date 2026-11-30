import ActivityKit
import SwiftUI
import WidgetKit
import WidgetShared

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            // 잠금 화면과 배너
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.attributes.session.title)
                        .font(.system(size: 17))
                        .lineLimit(1)
                    context.state.remainingTime
                        .font(.system(size: 64, weight: .light))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: context.state.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 40, weight: .light))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 30)
            .padding(.vertical, 20)
            .activityBackgroundTint(Color.widgetBackground)
            .activitySystemActionForegroundColor(.white)
            .widgetURL(FocusDeepLink.detail.url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.session.title)
                        .font(.subheadline)
                        .lineLimit(1)
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    context.state.remainingTime
                        .font(.title2.monospacedDigit())
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    FocusProgressBar(session: context.attributes.session, state: context.state)
                        .tint(Color.widgetCyan)
                }
            } compactLeading: {
                Image(systemName: context.state.isPaused ? "play.circle.fill" : "timer")
                    .foregroundStyle(Color.widgetCyan)
            } compactTrailing: {
                context.state.remainingTime
                    .font(.caption.monospacedDigit())
                    .fontWeight(.medium)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 48)
            } minimal: {
                context.state.remainingTime
                    .font(.system(size: 10).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 36)
            }
            .keylineTint(Color.widgetCyan)
            .widgetURL(FocusDeepLink.detail.url)
        }
    }
}

private extension FocusActivityAttributes.ContentState {
    var remainingTime: RemainingTimeText {
        RemainingTimeText(endDate: isPaused ? nil : endDate, remainingSeconds: remainingSeconds)
    }
}

/// 집중한 시간의 비율. 돌고 있으면 시스템이 알아서 채워 그린다.
private struct FocusProgressBar: View {
    let session: FocusWidgetSession
    let state: FocusActivityAttributes.ContentState

    var body: some View {
        if state.isPaused || session.totalSeconds <= 0 {
            ProgressView(value: elapsedRatio)
        } else {
            let start = state.endDate.addingTimeInterval(-TimeInterval(session.totalSeconds))
            ProgressView(timerInterval: start...state.endDate, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
        }
    }

    private var elapsedRatio: Double {
        guard session.totalSeconds > 0 else { return 0 }
        return min(1, max(0, 1 - Double(state.remainingSeconds) / Double(session.totalSeconds)))
    }
}

#Preview("Lock screen", as: .content, using: FocusActivityAttributes(session: .preview)) {
    FocusLiveActivity()
} contentStates: {
    FocusActivityAttributes.ContentState(endDate: .now.addingTimeInterval(750), remainingSeconds: 750, isPaused: false)
    FocusActivityAttributes.ContentState(endDate: .now.addingTimeInterval(750), remainingSeconds: 750, isPaused: true)
}
