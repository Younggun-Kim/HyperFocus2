import SwiftUI
import WidgetKit
import WidgetShared

struct FocusWidgetEntry: TimelineEntry {
    let date: Date
    let state: FocusWidgetState
    let quickStart: FocusQuickStart
}

struct FocusWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> FocusWidgetEntry {
        FocusWidgetEntry(date: .now, state: .ready, quickStart: FocusQuickStart())
    }

    func getSnapshot(in context: Context, completion: @escaping (FocusWidgetEntry) -> Void) {
        completion(Self.entries(store: .shared, now: .now)[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FocusWidgetEntry>) -> Void) {
        // 상태가 바뀌면 앱이 다시 그리게 한다. 그 사이에는 시간이 지나 넘어가는 시각만 넣어 둔다.
        completion(Timeline(entries: Self.entries(store: .shared, now: .now), policy: .never))
    }

    /// 지금 상태와, 앱이 알리지 않아도 시간이 지나 넘어갈 상태들.
    static func entries(store: FocusWidgetStore, now: Date) -> [FocusWidgetEntry] {
        let state = store.state
        let quickStart = store.quickStart
        return ([now] + state.transitionDates(after: now)).map {
            FocusWidgetEntry(date: $0, state: state.resolved(at: $0), quickStart: quickStart)
        }
    }
}

struct FocusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.hyperfocus.timer", provider: FocusWidgetProvider()) { entry in
            FocusWidgetView(entry: entry)
        }
        .configurationDisplayName("HyperFocus")
        .description("See your focus session and start one right away.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FocusWidgetView: View {
    let entry: FocusWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .systemMedium: MediumFocusWidget(entry: entry)
            default: SmallFocusWidget(entry: entry)
            }
        }
        .containerBackground(Color.widgetBackground, for: .widget)
        .widgetURL(entry.state.deepLink.url)
    }
}

#Preview("Small", as: .systemSmall) {
    FocusWidget()
} timeline: {
    FocusWidgetEntry.preview(.ready)
    FocusWidgetEntry.preview(.countingDown(.preview, endDate: .now.addingTimeInterval(1_500)))
    FocusWidgetEntry.preview(.paused(.preview, remainingSeconds: 750))
    FocusWidgetEntry.preview(.completed(at: .now))
}

#Preview("Medium", as: .systemMedium) {
    FocusWidget()
} timeline: {
    FocusWidgetEntry.preview(.ready)
    FocusWidgetEntry.preview(.countingDown(.preview, endDate: .now.addingTimeInterval(1_500)))
    FocusWidgetEntry.preview(.paused(.preview, remainingSeconds: 750))
    FocusWidgetEntry.preview(.completed(at: .now))
}

private extension FocusWidgetState {
    /// 진행 중인 세션이 있으면 그 세션을 보여 주고, 없으면 바로 시작한다.
    var deepLink: FocusDeepLink {
        switch self {
        case .countingDown, .paused: .detail
        case .ready, .completed: .start
        }
    }
}

extension FocusWidgetSession {
    static let preview = FocusWidgetSession(id: "preview", goal: "Reading Book", totalSeconds: 1_500)
}

extension FocusWidgetEntry {
    static func preview(_ state: FocusWidgetState) -> Self {
        FocusWidgetEntry(date: .now, state: state, quickStart: FocusQuickStart(goal: "Reading Book"))
    }
}
