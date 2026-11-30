import Foundation

/// 앱과 위젯이 함께 읽고 쓰는 저장소. App Group의 UserDefaults에 둔다.
public struct FocusWidgetStore: @unchecked Sendable {
    private enum Key {
        static let state = "focusWidget.state.v1"
        static let quickStart = "focusWidget.quickStart.v1"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Info.plist의 `APP_GROUP_ID`로 만든 저장소. 값이 없으면(Example 앱) 그 앱만의 저장소를 쓴다.
    public static let shared: FocusWidgetStore = {
        let groupID = Bundle.main.object(forInfoDictionaryKey: "APP_GROUP_ID") as? String
        let defaults = groupID.flatMap { $0.isEmpty ? nil : UserDefaults(suiteName: $0) }
        return FocusWidgetStore(defaults: defaults ?? .standard)
    }()

    /// 남긴 값이 없거나 읽지 못하면 `ready`다.
    public var state: FocusWidgetState {
        read(FocusWidgetState.self, Key.state) ?? .ready
    }

    public func save(_ state: FocusWidgetState) {
        write(state, Key.state)
    }

    /// 한 번도 시작하지 않았으면 기본값이다.
    public var quickStart: FocusQuickStart {
        read(FocusQuickStart.self, Key.quickStart) ?? FocusQuickStart()
    }

    public func save(_ quickStart: FocusQuickStart) {
        write(quickStart, Key.quickStart)
    }

    private func read<Value: Decodable>(_ type: Value.Type, _ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func write<Value: Encodable>(_ value: Value, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}
