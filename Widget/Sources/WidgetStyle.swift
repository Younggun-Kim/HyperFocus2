import SwiftUI
import WidgetShared

extension Color {
    static let widgetBackground = Color.black
    static let widgetCyan = Color(red: 0, green: 0.753, blue: 0.91)
    static let widgetBlue = Color(red: 0.235, green: 0.827, blue: 0.996)
    static let widgetRed = Color(red: 1, green: 0.259, blue: 0.271)
}

/// 위젯에 보여 주는 문구.
enum WidgetText {
    /// 목표를 적지 않은 세션의 이름
    static let untitled = "Focus"

    /// `05:00`, 한 시간부터는 `1:00:00`
    static func time(seconds: Int) -> String {
        let seconds = max(0, seconds)
        let (hours, minutes, rest) = (seconds / 3600, seconds % 3600 / 60, seconds % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, rest)
            : String(format: "%02d:%02d", minutes, rest)
    }
}

extension FocusWidgetSession {
    var title: String { goal ?? WidgetText.untitled }
}

/// 남은 시간. 돌고 있으면 시스템이 알아서 줄여 그린다.
struct RemainingTimeText: View {
    /// 타이머가 0이 되는 시각. 멈춰 있으면 nil이다.
    let endDate: Date?
    let remainingSeconds: Int

    var body: some View {
        if let endDate {
            Text(timerInterval: Date.now...max(endDate, .now), countsDown: true)
        } else {
            Text(WidgetText.time(seconds: remainingSeconds))
        }
    }
}
