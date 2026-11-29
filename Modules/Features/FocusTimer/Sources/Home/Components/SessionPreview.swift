import DesignSystem
import SwiftUI
import Util

/// 시작할 세션의 시간을 화면 가운데에 크게 보여 준다. 무엇을 시작하는지 보면서 시작하게 한다.
struct SessionPreview: View {
    /// 고른 시간(초). 없으면 아무것도 그리지 않는다.
    let seconds: Int?

    var body: some View {
        if let seconds {
            VStack(spacing: 6) {
                Text(TimeFormatter.minuteSecond(from: seconds))
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("Ready when you are")
                    .font(.system(size: 14))
                    .opacity(0.55)
            }
            .foregroundStyle(DesignSystemAsset.Colors.labelPrimary.swiftUIColor)
            .animation(.easeInOut(duration: 0.2), value: seconds)
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview {
    SessionPreview(seconds: 1500)
}
