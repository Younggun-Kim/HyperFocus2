import Domain

extension FocusAbandonReason {
    /// 이유를 고르는 버튼과, 그만둔 뒤 홈에 띄우는 안내가 함께 쓰는 문구.
    var title: String {
        switch self {
        case .mindWandered: "My mind wandered 🦋"
        case .interrupted: "I got interrupted 🔔"
        case .discarded: "Just discard it 🗑️"
        }
    }
}
