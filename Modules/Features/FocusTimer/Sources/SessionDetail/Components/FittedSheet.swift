import SwiftUI

extension View {
    /// 시트 높이를 이 내용의 높이에 맞춘다.
    func fittedSheet() -> some View {
        modifier(FittedSheet())
    }
}

private struct FittedSheet: ViewModifier {
    @State private var contentHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            .presentationDetents(contentHeight > 0 ? [.height(contentHeight)] : [.medium])
    }
}
