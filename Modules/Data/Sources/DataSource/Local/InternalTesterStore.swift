import Foundation

/// 이 기기를 내부 테스터로 표시했는지 UserDefaults에 남긴다. 키는 원본 앱과 같다.
struct InternalTesterStore: Sendable {
    /// UserDefaults는 여러 스레드에서 써도 안전하다(Apple 문서). SDK가 아직 `Sendable`로 표시하지 않았다.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "isInternalTester") {
        self.defaults = defaults
        self.key = key
    }

    func load() -> Bool {
        defaults.bool(forKey: key)
    }

    func save(_ isInternalTester: Bool) {
        defaults.set(isInternalTester, forKey: key)
    }
}
