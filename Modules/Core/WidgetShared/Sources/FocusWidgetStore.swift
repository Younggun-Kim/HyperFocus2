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

    /// 원본 앱이 App Group에 남긴 값을 옮기고 옛 키를 지운다. 앱이 저장소를 쓰기 전에 한 번 부른다.
    ///
    /// 마지막으로 시작한 목표와 시간만 옮긴다. 세션 상태는 원본 앱의 세션이 끝나면 의미가 없어 지운다.
    /// 새 키에 이미 값이 있으면 그 값을 둔다.
    public func migrateLegacyValues() {
        defer { LegacyKey.all.forEach(defaults.removeObject(forKey:)) }

        guard defaults.data(forKey: Key.quickStart) == nil,
              let legacy = read(LegacyQuickStart.self, LegacyKey.lastSessionParams),
              legacy.durationSeconds > 0
        else { return }
        let goal = legacy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        save(FocusQuickStart(goal: goal.isEmpty ? nil : goal, durationSeconds: legacy.durationSeconds))
    }

    private func read<Value: Decodable>(_ type: Value.Type, _ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func write<Value: Encodable>(_ value: Value, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

// MARK: - 원본 앱의 저장 형식

private enum LegacyKey {
    static let lastSessionParams = "widgetLastSessionParams"
    static let all = [lastSessionParams, "widgetSessionState", "widgetSessionEndDate", "widgetSessionTitle"]
}

/// 원본 앱 `WidgetLastSessionParams`의 저장 형식. `inputMethod`는 읽지 않는다.
private struct LegacyQuickStart: Decodable {
    let name: String
    let durationSeconds: Int
}
