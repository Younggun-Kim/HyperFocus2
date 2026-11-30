import SwiftUI
import WidgetShared

struct MediumFocusWidget: View {
    let entry: FocusWidgetEntry

    var body: some View {
        switch entry.state {
        case .ready:
            // 눌렀을 때 시작할 세션을 미리 보여 준다.
            row(
                title: entry.quickStart.goal ?? WidgetText.untitled,
                symbol: "play.circle",
                symbolColor: .widgetBlue
            ) {
                Text(WidgetText.time(seconds: entry.quickStart.durationSeconds))
            }
        case let .countingDown(session, endDate):
            row(title: session.title, symbol: "pause.circle") {
                RemainingTimeText(endDate: endDate, remainingSeconds: 0)
            }
        case let .paused(session, remainingSeconds):
            row(title: session.title, symbol: "play.circle") {
                RemainingTimeText(endDate: nil, remainingSeconds: remainingSeconds)
            }
        case .completed:
            row(title: "", symbol: "checkmark.circle", color: .widgetBlue, symbolColor: .widgetBlue) {
                Text("Finish!")
            }
        }
    }

    private func row(
        title: String,
        symbol: String,
        color: Color = .white,
        symbolColor: Color = .white,
        @ViewBuilder time: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17))
                .lineLimit(1)
            HStack {
                time()
                    .font(.system(size: 64, weight: .light))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer()
                Image(systemName: symbol)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .foregroundStyle(symbolColor)
            }
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
