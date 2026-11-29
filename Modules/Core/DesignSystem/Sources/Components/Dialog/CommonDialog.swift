import SwiftUI

/// 화면 가운데에 뜨는 물음. 버튼을 위에서 아래로 쌓고, 버튼마다 강조를 다르게 줄 수 있다.
public struct CommonDialog: View {
    public struct Button: Identifiable {
        public enum Style: Sendable {
            /// 권하는 선택. 파란색으로 채운다.
            case primary
            case secondary
            /// 되돌릴 수 없는 선택. 글자를 빨간색으로 쓴다.
            case destructive
        }

        public let id: Int
        let title: String
        let style: Style
        let action: () -> Void

        /// - Parameter id: 다이얼로그 안에서 버튼을 구분하는 값. 보통 순서를 쓴다.
        public init(id: Int, title: String, style: Style = .secondary, action: @escaping () -> Void) {
            self.id = id
            self.title = title
            self.style = style
            self.action = action
        }
    }

    private let title: String
    private let message: String?
    private let buttons: [Button]

    public init(title: String, message: String? = nil, buttons: [Button]) {
        self.title = title
        self.message = message
        self.buttons = buttons
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                if let message {
                    Text(message)
                        .font(.title3)
                }
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 8, leading: 8, bottom: 16, trailing: 8))

            ForEach(buttons) { button in
                SwiftUI.Button(action: button.action) {
                    Text(button.title)
                        .font(.title3.bold())
                        .foregroundStyle(button.style.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(button.style.background, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        // 밝은 화면 위에서도 흰 글자가 읽히도록 어두운 재질로 고정한다.
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, 50)
    }
}

private extension CommonDialog.Button.Style {
    var foreground: Color {
        switch self {
        case .primary, .secondary: .white
        case .destructive: DesignSystemAsset.Colors.systemRed.swiftUIColor
        }
    }

    var background: Color {
        switch self {
        case .primary: DesignSystemAsset.Colors.systemBlue.swiftUIColor
        case .secondary, .destructive: Color.white.opacity(0.18)
        }
    }
}

public extension View {
    /// `dialog`가 nil이 아니면 화면을 어둡게 덮고 그 위에 다이얼로그를 띄운다.
    ///
    /// 버튼으로만 닫힌다. 바깥을 눌러도 닫히지 않는다. 닫는 것은 상태 주인이 `dialog`를 nil로 바꿔서 한다.
    func dialog(_ dialog: CommonDialog?) -> some View {
        overlay {
            if let dialog {
                ZStack {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                    dialog
                }
                .transition(.opacity)
                .accessibilityAddTraits(.isModal)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: dialog != nil)
    }
}

#Preview {
    Color.gray
        .ignoresSafeArea()
        .dialog(
            CommonDialog(
                title: "Just getting started",
                message: "Short sessions count too.\nSave it, or keep going.",
                buttons: [
                    .init(id: 0, title: "Keep going", style: .primary, action: {}),
                    .init(id: 1, title: "Save it", action: {}),
                    .init(id: 2, title: "Discard", style: .destructive, action: {}),
                ]
            )
        )
}
