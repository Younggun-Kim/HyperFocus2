import DesignSystem
import SwiftUI

/// 끝낸 세션을 밖으로 보낼 때 쓰는 정사각형 카드. 화면에 그리지 않고 이미지로만 만든다.
struct FocusShareCard: View {
    let content: ShareCardContent

    /// 카드 한 변. SNS 피드와 스토리 어느 쪽에 올려도 깨지지 않는 크기다.
    static let side: CGFloat = 1080

    private static let accent = DesignSystemAsset.Colors.systemBlue.swiftUIColor

    var body: some View {
        ZStack {
            Color.black

            VStack(alignment: .leading, spacing: 0) {
                Text("HYPERFOCUS")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .kerning(6)
                    .foregroundStyle(.white.opacity(0.45))

                Spacer()

                // 집중한 시간을 크게, 목표 시간은 옆에 작게 둔다. 목표가 커 보이면 못 채웠다는 말이 된다.
                HStack(alignment: .lastTextBaseline, spacing: 20) {
                    Text(content.duration)
                        .font(.system(size: 112, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    if let target = content.target {
                        Text(target)
                            .font(.system(size: 44, weight: .regular, design: .rounded))
                            .foregroundStyle(.white.opacity(0.4))
                    }
                }
                .minimumScaleFactor(0.5)
                .lineLimit(1)

                Text(content.headline)
                    .font(.system(size: 52, weight: .semibold, design: .rounded))
                    .foregroundStyle(Self.accent)
                    .padding(.top, 16)
                    .fixedSize(horizontal: false, vertical: true)

                progressBar
                    .padding(.top, 56)

                if let goal = content.goal {
                    Text(goal)
                        .font(.system(size: 40, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                        .padding(.top, 36)
                }

                Spacer()

                Text("No shame. No guilt.")
                    .font(.system(size: 36, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(88)
        }
        .frame(width: Self.side, height: Self.side)
    }

    /// 목표 시간 중 채운 만큼. 채우지 못한 부분은 테두리로 남겨 숨기지 않는다.
    private var progressBar: some View {
        RoundedRectangle(cornerRadius: 14)
            .stroke(.white.opacity(0.22), lineWidth: 3)
            .frame(height: 28)
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Self.accent)
                        .frame(width: max(28, geometry.size.width * content.ratio))
                }
            }
    }
}

extension FocusShareCard {
    /// 공유할 이미지. 만들지 못하면 nil이다.
    /// 카드가 이미 1080pt라 배율은 1로 둔다. 기기 배율을 곱하면 공유 시트가 느려질 만큼 커진다.
    @MainActor
    func rendered() -> Image? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 1
        return renderer.uiImage.map(Image.init(uiImage:))
    }
}

#Preview("25분을 다 채움") {
    FocusShareCard(content: ShareCardContent(actualSeconds: 1500, targetSeconds: 1500, goal: "Write the report"))
        .scaleEffect(0.3)
}

#Preview("4분에 끝냄") {
    FocusShareCard(content: ShareCardContent(actualSeconds: 240, targetSeconds: 1500, goal: nil))
        .scaleEffect(0.3)
}
