import Foundation
import os

/// 마지막으로 고른 소리와 마지막으로 쓴 배경음을 UserDefaults에 남긴다.
struct SoundSelectionStore: Sendable {
    struct Record: Codable, Equatable, Sendable {
        var backgroundID: String?
        var alarmID: String?
        /// 마지막으로 쓴 배경음. 고르지 않고 목록의 첫 소리를 쓴 것도 담는다.
        var lastUsedBackgroundID: String?
    }

    /// UserDefaults는 여러 스레드에서 써도 안전하다(Apple 문서). SDK가 아직 `Sendable`로 표시하지 않았다.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "focus.soundSelection.v1") {
        self.defaults = defaults
        self.key = key
    }

    func load() -> Record {
        guard let data = defaults.data(forKey: key) else { return Record() }
        do {
            return try JSONDecoder().decode(Record.self, from: data)
        } catch {
            // 읽지 못하는 값은 없는 것으로 본다.
            Logger.data.error("고른 소리 읽기 실패: \(String(describing: error))")
            return Record()
        }
    }

    func save(_ record: Record) {
        do {
            defaults.set(try JSONEncoder().encode(record), forKey: key)
        } catch {
            Logger.data.error("고른 소리 저장 실패: \(String(describing: error))")
        }
    }
}
