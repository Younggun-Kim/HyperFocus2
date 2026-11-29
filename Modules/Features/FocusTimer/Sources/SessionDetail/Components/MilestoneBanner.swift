import DesignSystem
import SwiftUI

extension View {
    /// 타이머 아래에 잠깐 떠 있다가 사라지는 응원.
    ///
    /// `message`가 nil이 아니면 보이고, `duration`이 지나면 바인딩에 nil을 넣는다.
    func milestone(message: Binding<String?>, duration: Duration = .seconds(3)) -> some View {
        modifier(MilestoneModifier(message: message, duration: duration))
    }
}

private struct MilestoneModifier: ViewModifier {
    @Binding var message: String?
    let duration: Duration

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let message {
                    Text(message)
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .foregroundStyle(DesignSystemAsset.Colors.systemBlue.swiftUIColor)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 240)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .accessibilityAddTraits(.isStaticText)
                        // 다른 문구로 바뀌면 시간을 다시 잰다. 뷰가 사라지면 Task도 취소된다.
                        .task(id: message) {
                            try? await Task.sleep(for: duration)
                            guard !Task.isCancelled else { return }
                            self.message = nil
                        }
                }
            }
            .animation(.easeInOut, value: message)
    }
}
