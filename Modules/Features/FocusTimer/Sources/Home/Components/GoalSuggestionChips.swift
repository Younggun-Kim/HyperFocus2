import DesignSystem
import Domain
import SwiftUI

/// 지난 기록에서 뽑은 목표 칩.
///
/// 받기 전에는 자리만 그려 두고, 받았는데 비어 있으면(기록이 없는 사용자) 줄을 감춘다.
/// 목표 입력란으로 시선을 보내려는 것이다.
struct GoalSuggestionChips: View {
    /// nil이면 아직 받지 못했다.
    let suggestions: [FocusGoalSuggestion]?
    let selected: FocusGoalSuggestion?
    let onSelect: (FocusGoalSuggestion) -> Void

    /// 칩이 너무 길어지지 않게 자르는 글자 수
    private static let maxTitleLength = 12

    var body: some View {
        if suggestions?.isEmpty != true {
            ChipRow(spacing: 12) {
                if let suggestions {
                    ForEach(suggestions) { suggestion in
                        SelectableChip(
                            title: Self.title(suggestion.goal),
                            isSelected: suggestion == selected,
                            style: .line,
                            size: .medium,
                            onSelect: { onSelect(suggestion) }
                        )
                    }
                } else {
                    PlaceholderChips(count: 3, style: .line, size: .medium)
                }
            }
        }
    }

    private static func title(_ goal: String) -> String {
        goal.count > maxTitleLength ? "\(goal.prefix(maxTitleLength))…" : goal
    }
}

#Preview {
    VStack(spacing: 20) {
        GoalSuggestionChips(
            suggestions: [
                FocusGoalSuggestion(goal: "Reading", durationSeconds: 1500),
                FocusGoalSuggestion(goal: "Writing a very long report", durationSeconds: 900),
            ],
            selected: nil,
            onSelect: { _ in }
        )
        GoalSuggestionChips(suggestions: nil, selected: nil, onSelect: { _ in })
    }
}
