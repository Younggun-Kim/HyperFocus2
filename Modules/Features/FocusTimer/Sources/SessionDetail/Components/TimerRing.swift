import SwiftUI
import Util

/// 남은 시간을 고리와 숫자로 보여 준다.
struct TimerRing: View {
    let remainingSeconds: Int
    /// 남은 시간의 비율(1 → 0)
    let progress: Double

    private static let ringColor = Color(red: 60 / 255, green: 211 / 255, blue: 254 / 255)
    private static let lineWidth: CGFloat = 80

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.1), lineWidth: Self.lineWidth)
                .padding(40)

            Circle()
                .trim(from: 1 - progress, to: 1)
                .stroke(
                    LinearGradient(
                        colors: [Self.ringColor.opacity(0.8), Self.ringColor.opacity(0.24)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: .blue.opacity(0.5), radius: 10)
                .padding(40)
                .animation(.linear(duration: 1), value: progress)

            Text(TimeFormatter.minuteSecond(from: remainingSeconds))
                .font(.largeTitle.bold())
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .frame(width: 300, height: 300)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time remaining")
        .accessibilityValue(TimeFormatter.minuteSecond(from: remainingSeconds))
    }
}

#Preview {
    TimerRing(remainingSeconds: 900, progress: 0.6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
}
