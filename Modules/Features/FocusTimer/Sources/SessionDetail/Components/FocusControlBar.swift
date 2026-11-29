import DesignSystem
import SwiftUI

/// 타이머 아래의 버튼 줄. 왼쪽은 끝내기, 가운데는 시작·멈춤이고 오른쪽은 화면마다 다르다.
struct FocusControlBar<Trailing: View>: View {
    let isRunning: Bool
    let onCheck: () -> Void
    let onPlay: () -> Void
    let onPause: () -> Void
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(alignment: .bottom, spacing: 30) {
            Button(action: onCheck) {
                DesignSystemAsset.Assets.icCheck.swiftUIImage
            }
            .accessibilityLabel("Finish session")

            Button(action: isRunning ? onPause : onPlay) {
                (isRunning ? DesignSystemAsset.Assets.icPause : DesignSystemAsset.Assets.icPlay).swiftUIImage
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
            }
            .accessibilityLabel(isRunning ? "Pause" : "Resume")

            trailing
        }
        .buttonStyle(.plain)
    }
}

/// 배경음을 켜고 끄는 버튼. 아래에는 지금 고른 소리의 이름을 보여 주고, 누르면 고르는 시트를 연다.
struct SoundControl: View {
    let isOn: Bool
    /// 고른 배경음의 이름. 아직 받지 못했으면 nil이다.
    let soundName: String?
    let onToggle: () -> Void
    let onPick: () -> Void

    var body: some View {
        Button(action: onToggle) {
            (isOn ? DesignSystemAsset.Assets.icSound : DesignSystemAsset.Assets.icSoundMute).swiftUIImage
        }
        .accessibilityLabel("Background sound")
        .accessibilityValue(isOn ? "On" : "Off")
        .overlay(alignment: .bottom) {
            Button(action: onPick) {
                HStack(spacing: 2) {
                    Text(isOn ? (soundName ?? "") : "No sound")
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                // 글자가 작아도 누를 수 있게 넓힌다.
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .fixedSize()
            // 아이콘 바로 아래에 둔다. 버튼 줄의 정렬에는 끼어들지 않는다.
            .alignmentGuide(.bottom) { $0[.top] }
            .accessibilityLabel("Pick your sound")
        }
    }
}

#Preview {
    FocusControlBar(isRunning: true, onCheck: {}, onPlay: {}, onPause: {}) {
        SoundControl(isOn: true, soundName: "Campfire", onToggle: {}, onPick: {})
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.gray)
}
