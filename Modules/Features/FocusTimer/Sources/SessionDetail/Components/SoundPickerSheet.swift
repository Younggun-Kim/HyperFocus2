import DesignSystem
import Domain
import SwiftUI

struct SoundPickerSheet: View {
    let backgrounds: [FocusSound]
    let alarms: [FocusSound]
    /// 배경음을 꺼 두었으면 nil이다.
    let selectedBackgroundID: FocusSound.ID?
    let selectedAlarmID: FocusSound.ID?
    /// nil이면 "배경음 없음"을 골랐다.
    let onSelectBackground: (FocusSound?) -> Void
    let onSelectAlarm: (FocusSound) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Pick your sound")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 8)

                section("While you focus") {
                    // 끄는 선택지를 먼저 둔다. 조용해야 집중되는 사람도 바로 찾을 수 있다.
                    row(title: "No background sound", detail: "", isSelected: selectedBackgroundID == nil) {
                        onSelectBackground(nil)
                    }
                    ForEach(backgrounds) { sound in
                        row(title: sound.name, detail: sound.detail, isSelected: sound.id == selectedBackgroundID) {
                            onSelectBackground(sound)
                        }
                    }
                }

                if !alarms.isEmpty {
                    section("When time's up") {
                        ForEach(alarms) { sound in
                            row(title: sound.name, detail: sound.detail, isSelected: sound.id == selectedAlarmID) {
                                onSelectAlarm(sound)
                            }
                        }
                    }
                }
            }
            .padding(.top, 24)
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.bold())
                .kerning(0.8)
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func row(
        title: String,
        detail: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(.primary)
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.bold())
                        .foregroundStyle(Self.accent)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? AnyShapeStyle(Self.accent.opacity(0.1)) : AnyShapeStyle(.secondary.opacity(0.08)),
                in: RoundedRectangle(cornerRadius: 14)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private static let accent = DesignSystemAsset.Colors.systemBlue.swiftUIColor
}

#Preview {
    SoundPickerSheet(
        backgrounds: [
            FocusSound(
                id: "campfire",
                name: "Campfire",
                detail: "Relaxing campfire sounds for focus",
                kind: .background,
                filePath: ""
            ),
            FocusSound(id: "rain", name: "Rain", kind: .background, filePath: ""),
        ],
        alarms: [FocusSound(id: "lets-go", name: "Let's Go", kind: .alarm, filePath: "")],
        selectedBackgroundID: "campfire",
        selectedAlarmID: "lets-go",
        onSelectBackground: { _ in },
        onSelectAlarm: { _ in }
    )
}
