import DesignSystem
import Domain
import SwiftUI

/// 고를 수 있는 집중 시간 칩. 받기 전에는 자리만 그려 둔다.
struct DurationChips: View {
    let durations: [FocusDuration]
    let selected: FocusDuration?
    let onSelect: (FocusDuration) -> Void

    var body: some View {
        ChipRow(spacing: 20) {
            if durations.isEmpty {
                PlaceholderChips(count: 4, style: .default, size: .large)
            } else {
                ForEach(durations) { duration in
                    SelectableChip(
                        title: Self.title(duration),
                        isSelected: duration == selected,
                        style: .default,
                        size: .large,
                        onSelect: { onSelect(duration) }
                    )
                }
            }
        }
    }

    /// 서버가 문구를 주지 않은 시간은 분으로 보여 준다(예: `25min`).
    private static func title(_ duration: FocusDuration) -> String {
        duration.label ?? "\(duration.seconds / 60)min"
    }
}

#Preview {
    DurationChips(
        durations: FocusDuration.defaults,
        selected: FocusDuration.defaults.first,
        onSelect: { _ in }
    )
}
