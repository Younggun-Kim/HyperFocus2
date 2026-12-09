import Domain
import SwiftUI

/// 지금 목표 시간을 보여 주고, 누르면 다시 고르는 시트를 연다.
struct TargetControl: View {
    let seconds: Int
    let onPick: () -> Void

    var body: some View {
        Button(action: onPick) {
            HStack(spacing: 2) {
                Text("Goal \(seconds / 60) min")
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
            }
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.6))
            // 글자가 작아도 누를 수 있게 넓힌다.
            .padding(8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Change your focus goal")
        .accessibilityValue("\(seconds / 60) minutes")
    }
}

/// 하고 있는 세션의 목표 시간을 다시 고른다. 고르면 바로 바꾼다.
struct TargetPickerSheet: View {
    let selectedSeconds: Int
    /// 이보다 짧은 시간은 고를 수 없다.
    let minimumSeconds: Int
    let onSelect: (FocusDuration) -> Void

    private let durations = FocusDuration.defaults

    var body: some View {
        VStack(spacing: 20) {
            Text("How long this time?")
                .font(.title2.bold())

            DurationChips(
                durations: durations,
                selected: durations.first { $0.seconds == selectedSeconds },
                minimumSeconds: minimumSeconds,
                onSelect: onSelect
            )

            // 고르지 못하는 시간이 있을 때만 이유를 알린다.
            if durations.contains(where: { $0.seconds < minimumSeconds }) {
                Text("Options close to or below your focus so far aren't available.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
        .padding(.top, 40)
        .padding(.bottom, 32)
        .fittedSheet()
    }
}

#Preview("2분 집중한 뒤") {
    TargetPickerSheet(selectedSeconds: 1500, minimumSeconds: 150, onSelect: { _ in })
}

#Preview("10분 집중한 뒤") {
    TargetPickerSheet(selectedSeconds: 1500, minimumSeconds: 630, onSelect: { _ in })
}
