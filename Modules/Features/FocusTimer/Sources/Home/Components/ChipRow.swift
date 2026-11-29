import DesignSystem
import SwiftUI

/// 가로로 스크롤하는 칩 한 줄.
struct ChipRow<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: spacing) {
                content()
            }
            .padding(.horizontal, 24)
        }
    }
}

/// 목록을 받기 전에 칩 자리를 잡아 두는 회색 칩.
struct PlaceholderChips: View {
    let count: Int
    let style: CommonChipStyle
    let size: CommonChipSize

    var body: some View {
        ForEach(0..<count, id: \.self) { _ in
            CommonChip("Loading", isOn: .constant(false), style: style, size: size)
                .redacted(reason: .placeholder)
                .allowsHitTesting(false)
        }
        .accessibilityHidden(true)
    }
}

/// 고르는 칩. 이미 고른 칩을 다시 눌러도 고른 상태로 둔다.
struct SelectableChip: View {
    let title: String
    let isSelected: Bool
    let style: CommonChipStyle
    let size: CommonChipSize
    let onSelect: () -> Void

    var body: some View {
        CommonChip(
            title,
            isOn: Binding(get: { isSelected }, set: { _ in onSelect() }),
            style: style,
            size: size
        )
    }
}
