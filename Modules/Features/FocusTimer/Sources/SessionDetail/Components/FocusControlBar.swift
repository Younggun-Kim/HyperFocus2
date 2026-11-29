import DesignSystem
import SwiftUI

/// 집중 화면 아래의 버튼들(끝내기, 시작·멈춤).
struct FocusControlBar: View {
    let isRunning: Bool
    let onCheck: () -> Void
    let onPlay: () -> Void
    let onPause: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 30) {
            Button(action: onCheck) {
                checkIcon
            }
            .accessibilityLabel("Finish session")

            Button(action: isRunning ? onPause : onPlay) {
                (isRunning ? DesignSystemAsset.Assets.icPause : DesignSystemAsset.Assets.icPlay).swiftUIImage
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
            }
            .accessibilityLabel(isRunning ? "Pause" : "Resume")

            // 시작·멈춤 버튼이 화면 가운데에 오도록 왼쪽 버튼만큼 비워 둔다.
            checkIcon.hidden()
        }
        .buttonStyle(.plain)
    }

    private var checkIcon: some View {
        DesignSystemAsset.Assets.icCheck.swiftUIImage
    }
}

#Preview {
    FocusControlBar(isRunning: true, onCheck: {}, onPlay: {}, onPause: {})
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.gray)
}
