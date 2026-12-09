import DesignSystem
import Domain
import SwiftUI

/// 고를 수 있는 집중 시간 칩. 받기 전에는 자리만 그려 둔다.
///
/// 한 줄에 다 들어가면 양 끝에 맞춰 고르게 벌리고, 넘치면 가로로 스크롤한다.
struct DurationChips: View {
    let durations: [FocusDuration]
    let selected: FocusDuration?
    /// 이보다 짧은 시간은 고를 수 없다.
    var minimumSeconds = 0
    let onSelect: (FocusDuration) -> Void

    private static let minSpacing: CGFloat = 20

    var body: some View {
        ViewThatFits(in: .horizontal) {
            spreadRow
            ChipRow(spacing: Self.minSpacing) { chips }
        }
    }

    private var spreadRow: some View {
        HStack(spacing: 0) {
            if durations.isEmpty {
                PlaceholderChips(count: 4, style: .default, size: .large)
            } else {
                ForEach(Array(durations.enumerated()), id: \.element.id) { index, duration in
                    if index > 0 {
                        Spacer(minLength: Self.minSpacing)
                    }
                    chip(duration)
                }
            }
        }
        .padding(.horizontal, 24)
    }

    @ViewBuilder
    private var chips: some View {
        if durations.isEmpty {
            PlaceholderChips(count: 4, style: .default, size: .large)
        } else {
            ForEach(durations) { duration in
                chip(duration)
            }
        }
    }

    private func chip(_ duration: FocusDuration) -> some View {
        let isDisabled = duration.seconds < minimumSeconds
        return SelectableChip(
            title: Self.title(duration),
            isSelected: duration == selected,
            style: .default,
            size: .large,
            onSelect: { onSelect(duration) }
        )
        .disabled(isDisabled)
        .allowsHitTesting(!isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
    }

    /// 서버가 문구를 주지 않은 시간은 분으로 보여 준다(예: `25m`).
    private static func title(_ duration: FocusDuration) -> String {
        duration.label ?? "\(duration.seconds / 60)m"
    }
}

#Preview {
    DurationChips(
        durations: FocusDuration.defaults,
        selected: FocusDuration.defaults.first,
        onSelect: { _ in }
    )
}

#Preview("10분 집중한 뒤") {
    DurationChips(
        durations: FocusDuration.defaults,
        selected: FocusDuration.defaults[2],
        minimumSeconds: 630,
        onSelect: { _ in }
    )
}
