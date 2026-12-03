import CoreNetwork
import Domain
import Foundation
import os

/// 원본 앱이 남긴 토큰과 보내지 못한 세션 완료를 이 앱의 저장소로 옮기고, 옛 키를 지운다.
struct LegacyStorageMigration {
    static let tokenKey = "token"
    static let pendingCompletionsKey = "pendingSessionCompletions"

    nonisolated(unsafe) private let defaults: UserDefaults
    private let tokenStorage: any TokenStorage
    private let completionStore: PendingCompletionStore
    private let now: () -> Date

    init(
        defaults: UserDefaults = .standard,
        tokenStorage: any TokenStorage,
        completionStore: PendingCompletionStore,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.tokenStorage = tokenStorage
        self.completionStore = completionStore
        self.now = now
    }

    func run() {
        migrateToken()
        migratePendingCompletions()
    }

    // MARK: - 토큰

    private func migrateToken() {
        guard let data = defaults.data(forKey: Self.tokenKey) else { return }
        guard tokenStorage.load() == nil else {
            defaults.removeObject(forKey: Self.tokenKey)
            return
        }
        guard let legacy = try? JSONDecoder().decode(LegacyToken.self, from: data) else {
            Logger.data.error("원본 앱의 토큰을 읽지 못해 버린다")
            defaults.removeObject(forKey: Self.tokenKey)
            return
        }

        let token = AuthToken(
            accessToken: legacy.accessToken,
            refreshToken: legacy.refreshToken,
            tokenType: legacy.tokenType
        )
        tokenStorage.save(token)
        guard tokenStorage.load() == token else {
            Logger.data.error("원본 앱의 토큰을 키체인에 옮기지 못했다. 다음 실행에서 다시 시도한다")
            return
        }
        defaults.removeObject(forKey: Self.tokenKey)
    }

    // MARK: - 보내지 못한 세션 완료

    private func migratePendingCompletions() {
        guard let data = defaults.data(forKey: Self.pendingCompletionsKey) else { return }
        defer { defaults.removeObject(forKey: Self.pendingCompletionsKey) }

        guard let legacy = try? JSONDecoder().decode([LegacyPendingCompletion].self, from: data) else {
            Logger.data.error("원본 앱의 보류된 세션 완료를 읽지 못해 버린다")
            return
        }
        let existing = Set(completionStore.load().map(\.sessionID))
        for item in legacy where !existing.contains(item.sessionId) {
            guard let record = item.record else { continue }
            completionStore.add(record, now: now())
        }
    }
}

// MARK: - 원본 앱의 저장 형식

/// 원본 앱 `TokenEntity`의 저장 형식.
private struct LegacyToken: Decodable {
    let accessToken: String
    let refreshToken: String
    let tokenType: String
}

/// 원본 앱 `PendingCompletion`의 저장 형식.
private struct LegacyPendingCompletion: Decodable {
    let sessionId: String
    let actualDurationSeconds: Int
    let completionTypeRaw: String
    let targetDurationSeconds: Int?
    let queuedAt: Date
    let startedAt: Date?
    let name: String?

    /// 새 저장 형식으로 바꾼다. 완료로 보낼 수 없는 값이면 nil.
    var record: PendingCompletionStore.Record? {
        guard ["AUTO", "MANUAL"].contains(completionTypeRaw) else { return nil }
        return PendingCompletionStore.Record(
            sessionID: sessionId,
            actualDurationSeconds: actualDurationSeconds,
            targetDurationSeconds: targetDurationSeconds,
            completionType: completionTypeRaw,
            localStart: localStart,
            savedAt: queuedAt
        )
    }

    /// 기기에서 만든 세션을 서버에 만들 때 보낼 값.
    private var localStart: PendingCompletionStore.Record.LocalStart? {
        guard FocusSession.isLocal(id: sessionId), let startedAt else { return nil }
        let session = FocusSession(id: sessionId, startedAt: startedAt)
        guard let clientSessionID = session.clientSessionID else { return nil }
        return .init(
            clientSessionID: clientSessionID,
            name: name,
            targetDurationSeconds: targetDurationSeconds,
            startedAt: startedAt
        )
    }
}
