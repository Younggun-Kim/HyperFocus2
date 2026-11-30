import Foundation

/// 시스템이 준 푸시 토큰을 UserDefaults에 남긴다. 계정이 바뀌면 이 값을 새 계정으로 다시 등록한다.
struct PushTokenStore: Sendable {
    /// UserDefaults는 여러 스레드에서 써도 안전하다(Apple 문서). SDK가 아직 `Sendable`로 표시하지 않았다.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "push.token.v1") {
        self.defaults = defaults
        self.key = key
    }

    func load() -> String? {
        defaults.string(forKey: key)
    }

    func save(_ token: String) {
        defaults.set(token, forKey: key)
    }
}
