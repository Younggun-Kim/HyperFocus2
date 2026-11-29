import DesignSystem
import Domain
import SwiftUI

/// 세션을 끝내며 만족도를 고르고 기록에 남긴다.
struct SessionCompletedSheet: View {
    let satisfaction: FocusSatisfaction?
    let onSelect: (FocusSatisfaction) -> Void
    let onFinish: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("Dopamine Shower! \nFeels good, right? 🚿")
                .multilineTextAlignment(.center)
                .font(.largeTitle.bold())
                .foregroundStyle(DesignSystemAsset.Colors.systemBlue.swiftUIColor)
                .shadow(color: DesignSystemAsset.Colors.systemBlue.swiftUIColor.opacity(0.5), radius: 10)

            HStack {
                ForEach(FocusSatisfaction.allCases, id: \.self) { option in
                    CommonChip(option.title, isOn: binding(for: option), size: .small)
                    if option != FocusSatisfaction.allCases.last {
                        Spacer()
                    }
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 40)

            Button(action: onFinish) {
                Text("Finish Session")
                    .frame(maxWidth: .infinity)
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                    .padding()
                    .background(DesignSystemAsset.Colors.systemBlue.swiftUIColor, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
    }

    private func binding(for option: FocusSatisfaction) -> Binding<Bool> {
        Binding(
            get: { satisfaction == option },
            set: { _ in onSelect(option) }
        )
    }
}

private extension FocusSatisfaction {
    var title: String {
        switch self {
        case .hyperfocus: "🔥 (Hyperfocus!)"
        case .good: "🙂 (Good)"
        case .distracted: "🤯 (Distracted)"
        }
    }
}

#Preview {
    @Previewable @State var satisfaction: FocusSatisfaction? = .good

    SessionCompletedSheet(satisfaction: satisfaction, onSelect: { satisfaction = $0 }, onFinish: {})
}
