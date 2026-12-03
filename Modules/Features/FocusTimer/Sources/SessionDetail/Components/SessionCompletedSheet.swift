import DesignSystem
import Domain
import SwiftUI

struct SessionCompletedSheet: View {
    let satisfaction: FocusSatisfaction?
    let shareCard: ShareCardContent
    let onSelect: (FocusSatisfaction) -> Void
    let onShare: () -> Void
    let onFinish: () -> Void
    let onRest: () -> Void
    let onFeedback: () -> Void

    /// 공유할 이미지. 시트가 뜰 때 한 번 만든다. 만들지 못하면 공유 버튼을 그리지 않는다.
    @State private var shareImage: Image?

    /// 내용의 높이. 시트 높이를 여기에 맞춘다.
    @State private var contentHeight: CGFloat = 0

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

            VStack(spacing: 12) {
                // 공유를 끝내기 위에 둔다. 끝내기를 누르면 시트가 닫혀 공유할 기회가 사라진다.
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview("Share this", image: shareImage)) {
                        ButtonLabel(title: "Share this", color: DesignSystemAsset.Colors.systemBlue.swiftUIColor)
                    }
                    // ShareLink는 눌렀다는 것을 알려 주지 않아 탭을 함께 받는다.
                    .simultaneousGesture(TapGesture().onEnded(onShare))
                }

                Button(action: onFinish) {
                    ButtonLabel(title: "Finish Session", color: .secondary)
                }

                Button(action: onRest) {
                    ButtonLabel(title: "Take a 5m Break", color: DesignSystemAsset.Colors.systemGreen.swiftUIColor)
                }
            }
            .buttonStyle(.plain)

            Button(action: onFeedback) {
                Text("Got feedback? Tell us 💌")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                    .underline()
            }
            .buttonStyle(.plain)
            .padding(.top, 16)
        }
        .padding(.horizontal, 24)
        .padding(.top, 40)
        .padding(.bottom, 16)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .presentationDetents([.height(contentHeight)])
        .task(id: shareCard) {
            shareImage = FocusShareCard(content: shareCard).rendered()
        }
    }

    private func binding(for option: FocusSatisfaction) -> Binding<Bool> {
        Binding(
            get: { satisfaction == option },
            set: { _ in onSelect(option) }
        )
    }
}

private struct ButtonLabel: View {
    let title: String
    let color: Color

    var body: some View {
        Text(title)
            .frame(maxWidth: .infinity)
            .font(.title3.bold())
            .foregroundStyle(.white)
            .padding()
            .background(color, in: Capsule())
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

    SessionCompletedSheet(
        satisfaction: satisfaction,
        shareCard: ShareCardContent(actualSeconds: 1500, targetSeconds: 1500, goal: "Reading"),
        onSelect: { satisfaction = $0 },
        onShare: {},
        onFinish: {},
        onRest: {},
        onFeedback: {}
    )
}
