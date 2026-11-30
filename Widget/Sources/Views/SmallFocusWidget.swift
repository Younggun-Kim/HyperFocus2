import SwiftUI
import WidgetShared

struct SmallFocusWidget: View {
    let entry: FocusWidgetEntry

    var body: some View {
        switch entry.state {
        case .ready:
            symbol("play.circle", caption: Text("Start"), color: .widgetBlue)
        case let .countingDown(_, endDate):
            VStack(spacing: 8) {
                Image("ic_widget_start")
                    .resizable()
                    .frame(width: 96, height: 96)
                RemainingTimeText(endDate: endDate, remainingSeconds: 0)
                    .font(.title.bold())
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Color.widgetBlue)
            }
        case .paused:
            symbol("play.circle", caption: Text("Resume"), color: .widgetRed)
        case .completed:
            Image("ic_small_widget_completed")
                .resizable()
                .aspectRatio(contentMode: .fill)
        }
    }

    private func symbol(_ name: String, caption: Text, color: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: name)
                .resizable()
                .frame(width: 96, height: 96)
            caption.font(.title.bold())
        }
        .foregroundStyle(color)
    }
}
