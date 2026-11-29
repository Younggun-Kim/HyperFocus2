//
//  CommonInputField.swift
//  DesignSystem
//
//  Created by 김영건 on 11/28/26.
//

import SwiftUI

public struct CommonInputField: View {
    @Binding private var text: String
    /// TextField가 고치는 글. 바인딩이 입력을 고치거나 받지 않으면 바인딩 값으로 되돌린다.
    /// TextField를 바인딩에 바로 묶으면 값이 그대로일 때 다시 그려지지 않아 받지 않은 글이 남는다.
    @State private var draft: String
    private let placeholder: String
    private let style: CommonInputFieldStyle
    private let onAdd: () -> Void

    public init(
        text: Binding<String>,
        placeholder: String,
        style: CommonInputFieldStyle = .singleLine,
        onAdd: @escaping () -> Void
    ) {
        self._text = text
        self._draft = State(initialValue: text.wrappedValue)
        self.placeholder = placeholder
        self.style = style
        self.onAdd = onAdd
    }

    public var body: some View {
        HStack(alignment: style == .singleLine ? .center : .top, spacing: 8) {
            textField
            CommonInputFieldAddButton(action: onAdd)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
        .frame(height: style.height, alignment: style == .singleLine ? .center : .top)
        .background { style.background }
        .onChange(of: draft) { _, newValue in
            commit(newValue)
        }
        .onChange(of: text) { _, newValue in
            if draft != newValue {
                draft = newValue
            }
        }
    }

    /// 바인딩에 넘긴 뒤 바인딩이 실제로 가진 값과 다르면 그 값으로 맞춘다.
    private func commit(_ newValue: String) {
        guard newValue != text else { return }
        text = newValue
        guard text != newValue else { return }
        draft = text
    }

    @ViewBuilder
    private var textField: some View {
        switch style {
        case .singleLine:
            TextField(
                "",
                text: $draft,
                prompt: Text(placeholder).foregroundStyle(style.placeholderColor)
            )
            .modifier(InputTextModifier(fontSize: style.textFontSize))
            .onSubmit(onAdd)
        case .multiLine:
            // TextField의 prompt는 한 줄로만 그려져서 여러 줄 안내 문구는 직접 겹쳐 그린다.
            ZStack(alignment: .topLeading) {
                if draft.isEmpty {
                    Text(placeholder)
                        .font(.system(size: 17))
                        .tracking(-0.08)
                        .foregroundStyle(style.placeholderColor)
                        .allowsHitTesting(false)
                }
                TextField("", text: $draft, axis: .vertical)
                    .lineLimit(1...3)
                    .modifier(InputTextModifier(fontSize: style.textFontSize))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct InputTextModifier: ViewModifier {
    let fontSize: CGFloat

    func body(content: Content) -> some View {
        content
            .font(.system(size: fontSize))
            .tracking(-0.08)
            .foregroundStyle(DesignSystemAsset.Colors.systemBlue.swiftUIColor)
            .tint(DesignSystemAsset.Colors.systemBlue.swiftUIColor)
    }
}


#Preview {
    @Previewable @State var task = ""
    @Previewable @State var oneThing = ""

    VStack(spacing: 20) {
        CommonInputField(text: $task, placeholder: "What to focus on?") {}
        CommonInputField(
            text: $oneThing,
            placeholder: "What’s your one thing today?\n(Optional)",
            style: .multiLine
        ) {}
    }
    .padding(24)
    .background(Color(white: 0.17))
}
