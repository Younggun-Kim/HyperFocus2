import Foundation
import os

/// 서버에 보내지 못한 세션 완료를 UserDefaults에 남긴다.
struct PendingCompletionStore: Sendable {
    /// 보내지 못한 완료 한 건. 서버에 보낼 값 그대로 남긴다.
    struct Record: Codable, Equatable, Sendable {
        /// 기기에서 만든 세션을 서버에 만들 때 보낼 값.
        struct LocalStart: Codable, Equatable, Sendable {
            var clientSessionID: String
            var name: String?
            var targetDurationSeconds: Int?
            var startedAt: Date
        }

        var sessionID: String
        var actualDurationSeconds: Int
        /// 세션의 목표 시간(초). 이 필드가 생기기 전에 남긴 기록에는 없다.
        var targetDurationSeconds: Int?
        /// 서버 값: `AUTO` | `MANUAL`
        var completionType: String
        /// 서버 값: `HYPERFOCUS` | `GOOD` | `DISTRACTED`. 고르지 않았으면 없다.
        var satisfaction: String?
        /// 세션에서 쓴 배경음의 id. 모르면 없다. 이 필드가 생기기 전에 남긴 기록에도 없다.
        var ambientSound: String?
        /// 기기에서 만든 세션이면 있다. 서버에 세션을 먼저 만들고 완료를 보낸다. 이 필드가 생기기 전에 남긴 기록에는 없다.
        var localStart: LocalStart?
        /// 기기에 남긴 시각. 너무 오래된 것을 버리는 기준이다.
        var savedAt: Date
    }

    /// 이보다 오래된 완료는 버린다. 서버가 끝을 보고받지 못한 세션을 먼저 정리해서 보내도 남지 않는다.
    static let maxAge: TimeInterval = 24 * 60 * 60
    /// 넘으면 오래된 것부터 버린다.
    static let maxCount = 50

    /// UserDefaults는 여러 스레드에서 써도 안전하다(Apple 문서). SDK가 아직 `Sendable`로 표시하지 않았다.
    nonisolated(unsafe) private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = "focus.pendingCompletions.v1") {
        self.defaults = defaults
        self.key = key
    }

    func load() -> [Record] {
        guard let data = defaults.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([Record].self, from: data)
        } catch {
            // 읽지 못하는 값은 없는 것으로 본다.
            Logger.data.error("보류된 세션 완료 읽기 실패: \(String(describing: error))")
            return []
        }
    }

    /// 같은 세션이 이미 있으면 새 값으로 바꾼다. 오래된 것과 넘치는 것은 이때 버린다.
    func add(_ record: Record, now: Date) {
        save(Self.pruned(load().filter { $0.sessionID != record.sessionID } + [record], now: now))
    }

    /// 보낸 값이 그대로 남아 있을 때만 지운다. 그사이 같은 세션을 새 값으로 바꿨으면 새 값은 남는다.
    func remove(_ record: Record) {
        save(load().filter { $0 != record })
    }

    /// 지금 보낼 만한 것만 돌려준다. 오래된 것은 버리고 저장소에도 반영한다.
    func loadSendable(now: Date) -> [Record] {
        let records = load()
        let kept = Self.pruned(records, now: now)
        if kept != records {
            save(kept)
        }
        return kept
    }

    private func save(_ records: [Record]) {
        guard !records.isEmpty else {
            defaults.removeObject(forKey: key)
            return
        }
        do {
            defaults.set(try JSONEncoder().encode(records), forKey: key)
        } catch {
            Logger.data.error("보류된 세션 완료 저장 실패: \(String(describing: error))")
        }
    }

    private static func pruned(_ records: [Record], now: Date) -> [Record] {
        Array(records.filter { now.timeIntervalSince($0.savedAt) <= maxAge }.suffix(maxCount))
    }
}
