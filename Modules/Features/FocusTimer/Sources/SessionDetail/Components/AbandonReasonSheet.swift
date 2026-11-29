import DesignSystem
import Domain
import SwiftUI

/// 세션을 그만두는 이유를 고른다. 고르면 바로 그만둔다.
struct AbandonReasonSheet: View {
    let onSelect: (FocusAbandonReason) -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text("What broke the flow?")
                .multilineTextAlignment(.center)
                .font(.largeTitle.bold())
                .foregroundStyle(DesignSystemAsset.Colors.systemBlue.swiftUIColor)
                .shadow(color: DesignSystemAsset.Colors.systemBlue.swiftUIColor.opacity(0.5), radius: 10)
                .padding(.bottom, 32)

            ForEach(FocusAbandonReason.allCases, id: \.self) { reason in
                Button {
                    onSelect(reason)
                } label: {
                    Text(reason.title)
                        .frame(maxWidth: .infinity)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                        .padding()
                        .background(.secondary, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24)
    }
}

private extension FocusAbandonReason {
    var title: String {
        switch self {
        case .mindWandered: "My mind wandered 🦋"
        case .interrupted: "I got interrupted 🔔"
        case .discarded: "Just discard it 🗑️"
        }
    }
}

#Preview {
    AbandonReasonSheet(onSelect: { _ in })
}
