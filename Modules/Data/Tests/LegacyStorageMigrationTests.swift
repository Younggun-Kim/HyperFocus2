import CoreNetwork
import Domain
import Foundation
import Testing
@testable import Data

/// 원본 앱이 남긴 값을 옮기는 `LegacyStorageMigration`.
struct LegacyStorageMigrationTests {
    private static let token = AuthToken(accessToken: "access-1", refreshToken: "refresh-1", tokenType: "Bearer")
    private static let legacyTokenJSON =
        #"{"accessToken":"access-1","refreshToken":"refresh-1","expiresIn":3600,"tokenType":"Bearer"}"#

    /// 2026-02-03T01:00:00Z
    private static let queuedAt = Date(timeIntervalSince1970: 1_770_080_400)
    private static let queuedAtJSON = queuedAt.timeIntervalSinceReferenceDate
    private static let localUUID = "11111111-2222-3333-4444-555555555555"

    private let defaults = UserDefaults(suiteName: "LegacyStorageMigrationTests.\(UUID().uuidString)")!
    private let tokenStorage = InMemoryTokenStorage()
    private let completionStore: PendingCompletionStore
    private let soundStore: SoundSelectionStore
    private let reviewStore: ReviewPromptStore

    init() {
        completionStore = PendingCompletionStore(defaults: defaults)
        soundStore = SoundSelectionStore(defaults: defaults)
        reviewStore = ReviewPromptStore(defaults: defaults)
    }

    private func migration(tokenStorage: any TokenStorage? = nil, now: Date = queuedAt) -> LegacyStorageMigration {
        LegacyStorageMigration(
            defaults: defaults,
            tokenStorage: tokenStorage ?? self.tokenStorage,
            completionStore: completionStore,
            soundSelectionStore: soundStore,
            reviewPromptStore: reviewStore,
            now: { now }
        )
    }

    private func setLegacy(_ json: String, forKey key: String) {
        defaults.set(Data(json.utf8), forKey: key)
    }

    /// 원본 앱 `PendingCompletion` 한 건의 JSON.
    private static func legacyCompletion(
        sessionId: String = "session-1",
        completionTypeRaw: String = "AUTO",
        startedAt: Bool = false
    ) -> String {
        let start = startedAt ? #","startedAt":\#(queuedAtJSON - 1500),"name":"Reading","inputMethodRaw":"CHIP""# : ""
        return #"""
        {"sessionId":"\#(sessionId)","actualDurationSeconds":1500,"completionTypeRaw":"\#(completionTypeRaw)","saveToLog":true,"targetDurationSeconds":1500,"sessionTypeRaw":"SOLO","queuedAt":\#(queuedAtJSON)\#(start)}
        """#
    }

    // MARK: - 토큰

    @Test func 토큰을_키체인으로_옮기고_옛_키를_지운다() {
        setLegacy(Self.legacyTokenJSON, forKey: LegacyStorageMigration.tokenKey)

        migration().run()

        #expect(tokenStorage.load() == Self.token)
        #expect(defaults.data(forKey: LegacyStorageMigration.tokenKey) == nil)
    }

    @Test func 키체인에_토큰이_있으면_덮어쓰지_않는다() {
        let current = AuthToken(accessToken: "access-new", refreshToken: "refresh-new", tokenType: "Bearer")
        tokenStorage.save(current)
        setLegacy(Self.legacyTokenJSON, forKey: LegacyStorageMigration.tokenKey)

        migration().run()

        #expect(tokenStorage.load() == current)
        #expect(defaults.data(forKey: LegacyStorageMigration.tokenKey) == nil)
    }

    @Test func 키체인에_쓰지_못하면_옛_키를_남겨_다음에_다시_옮긴다() {
        setLegacy(Self.legacyTokenJSON, forKey: LegacyStorageMigration.tokenKey)

        migration(tokenStorage: UnwritableTokenStorage()).run()
        #expect(defaults.data(forKey: LegacyStorageMigration.tokenKey) != nil)

        migration().run()
        #expect(tokenStorage.load() == Self.token)
        #expect(defaults.data(forKey: LegacyStorageMigration.tokenKey) == nil)
    }

    @Test func 읽지_못하는_토큰은_버린다() {
        setLegacy(#"{"accessToken":"access-1"}"#, forKey: LegacyStorageMigration.tokenKey)

        migration().run()

        #expect(tokenStorage.load() == nil)
        #expect(defaults.data(forKey: LegacyStorageMigration.tokenKey) == nil)
    }

    @Test func 옛_값이_없으면_아무것도_바꾸지_않는다() {
        migration().run()
        migration().run()

        #expect(tokenStorage.load() == nil)
        #expect(completionStore.load().isEmpty)
    }

    // MARK: - 보내지 못한 세션 완료

    @Test func 서버_세션의_완료를_새_형식으로_옮기고_옛_키를_지운다() {
        setLegacy("[\(Self.legacyCompletion())]", forKey: LegacyStorageMigration.pendingCompletionsKey)

        migration().run()

        let expected = PendingCompletionStore.Record(
            sessionID: "session-1",
            actualDurationSeconds: 1500,
            targetDurationSeconds: 1500,
            completionType: "AUTO",
            savedAt: Self.queuedAt
        )
        #expect(completionStore.load() == [expected])
        #expect(defaults.data(forKey: LegacyStorageMigration.pendingCompletionsKey) == nil)
    }

    @Test func 기기에서_만든_세션은_서버에_만들_값을_함께_옮긴다() throws {
        let json = Self.legacyCompletion(sessionId: "local-\(Self.localUUID)", startedAt: true)
        setLegacy("[\(json)]", forKey: LegacyStorageMigration.pendingCompletionsKey)

        migration().run()

        let record = try #require(completionStore.load().first)
        #expect(record.sessionID == "local-\(Self.localUUID)")
        #expect(
            record.localStart
                == .init(
                    clientSessionID: Self.localUUID,
                    name: "Reading",
                    targetDurationSeconds: 1500,
                    startedAt: Self.queuedAt.addingTimeInterval(-1500)
                )
        )
    }

    @Test func 시작_시각이_없는_기기_세션은_서버에_만들_값_없이_옮긴다() throws {
        let json = Self.legacyCompletion(sessionId: "local-\(Self.localUUID)")
        setLegacy("[\(json)]", forKey: LegacyStorageMigration.pendingCompletionsKey)

        migration().run()

        let record = try #require(completionStore.load().first)
        #expect(record.localStart == nil)
    }

    @Test func 새_저장소에_같은_세션이_있으면_그대로_둔다() {
        let current = PendingCompletionStore.Record(
            sessionID: "session-1",
            actualDurationSeconds: 1200,
            completionType: "MANUAL",
            satisfaction: "GOOD",
            savedAt: Self.queuedAt
        )
        completionStore.add(current, now: Self.queuedAt)
        setLegacy("[\(Self.legacyCompletion())]", forKey: LegacyStorageMigration.pendingCompletionsKey)

        migration().run()

        #expect(completionStore.load() == [current])
    }

    @Test func 완료가_아닌_값과_하루_지난_것은_옮기지_않는다() {
        let items = [
            Self.legacyCompletion(sessionId: "abandoned", completionTypeRaw: "ABANDONED"),
            Self.legacyCompletion(sessionId: "kept"),
        ]
        setLegacy("[\(items.joined(separator: ","))]", forKey: LegacyStorageMigration.pendingCompletionsKey)

        migration(now: Self.queuedAt.addingTimeInterval(60)).run()
        #expect(completionStore.load().map(\.sessionID) == ["kept"])

        let staleDefaults = UserDefaults(suiteName: "LegacyStorageMigrationTests.\(UUID().uuidString)")!
        let staleStore = PendingCompletionStore(defaults: staleDefaults)
        staleDefaults.set(Data("[\(Self.legacyCompletion())]".utf8), forKey: LegacyStorageMigration.pendingCompletionsKey)
        LegacyStorageMigration(
            defaults: staleDefaults,
            tokenStorage: tokenStorage,
            completionStore: staleStore,
            soundSelectionStore: SoundSelectionStore(defaults: staleDefaults),
            reviewPromptStore: ReviewPromptStore(defaults: staleDefaults),
            now: { Self.queuedAt.addingTimeInterval(25 * 60 * 60) }
        ).run()
        #expect(staleStore.load().isEmpty)
        #expect(staleDefaults.data(forKey: LegacyStorageMigration.pendingCompletionsKey) == nil)
    }

    @Test func 읽지_못하는_완료_목록은_버린다() {
        setLegacy(#"[{"sessionId":"session-1"}]"#, forKey: LegacyStorageMigration.pendingCompletionsKey)

        migration().run()

        #expect(completionStore.load().isEmpty)
        #expect(defaults.data(forKey: LegacyStorageMigration.pendingCompletionsKey) == nil)
    }

    @Test func 옮긴_기기_세션은_다음_동기화에서_서버에_만든_뒤_완료를_보낸다() async throws {
        let json = Self.legacyCompletion(sessionId: "local-\(Self.localUUID)", startedAt: true)
        setLegacy("[\(json)]", forKey: LegacyStorageMigration.pendingCompletionsKey)
        migration().run()

        let created = #"""
            {"success": true, "data": {"id": "server-1", "name": "Reading", "targetDurationSeconds": 1500,
             "actualDurationSeconds": 0, "startedAt": "2026-02-03T00:35:00Z"}}
            """#
        let service = FakeAPIService(.json(created), .json(#"{"success": true, "data": {"id": "server-1"}}"#))
        let repository = FocusSessionRepository.live(service: service, store: completionStore, now: { Self.queuedAt })

        try await repository.syncPendingCompletions().get()

        let start = try #require(service.endpoints.first as? FocusAPI.Start)
        #expect(start.request.clientSessionId == Self.localUUID)
        #expect(start.request.startedAt == "2026-02-03T00:35:00Z")
        let complete = try #require(service.endpoints.last as? FocusAPI.Complete)
        #expect(complete.path == "/api/v1/focus/server-1/complete")
        #expect(complete.request.completionType == "AUTO")
        #expect(completionStore.load().isEmpty)
    }
}

extension LegacyStorageMigrationTests {
    // MARK: - 고른 배경음

    @Test func 고른_배경음과_마지막으로_쓴_배경음을_옮기고_옛_키를_지운다() {
        defaults.set("rain", forKey: LegacyStorageMigration.selectedBackgroundSoundKey)
        defaults.set("rain", forKey: LegacyStorageMigration.lastResolvedBackgroundSoundKey)

        migration().run()

        #expect(soundStore.load() == .init(backgroundID: "rain", lastUsedBackgroundID: "rain"))
        #expect(defaults.object(forKey: LegacyStorageMigration.selectedBackgroundSoundKey) == nil)
        #expect(defaults.object(forKey: LegacyStorageMigration.lastResolvedBackgroundSoundKey) == nil)
    }

    @Test func 고르지_않고_쓴_배경음만_있으면_고른_값은_비워_둔다() {
        defaults.set("forest", forKey: LegacyStorageMigration.lastResolvedBackgroundSoundKey)

        migration().run()

        #expect(soundStore.load() == .init(backgroundID: nil, lastUsedBackgroundID: "forest"))
    }

    @Test func 새_저장소에_고른_소리가_있으면_그대로_두고_옛_키만_지운다() {
        let current = SoundSelectionStore.Record(backgroundID: "waves", alarmID: "bell")
        soundStore.save(current)
        defaults.set("rain", forKey: LegacyStorageMigration.selectedBackgroundSoundKey)

        migration().run()

        #expect(soundStore.load() == current)
        #expect(defaults.object(forKey: LegacyStorageMigration.selectedBackgroundSoundKey) == nil)
    }

    // MARK: - 리뷰 요청 기록

    @Test func 완주_횟수와_리뷰를_물은_버전을_옮기고_옛_키를_지운다() {
        defaults.set(4, forKey: LegacyStorageMigration.completedSessionCountKey)
        defaults.set("1.1.7", forKey: LegacyStorageMigration.lastReviewRequestVersionKey)

        migration().run()

        #expect(reviewStore.load() == .init(completedSessionCount: 4, lastPromptedVersion: "1.1.7"))
        #expect(defaults.object(forKey: LegacyStorageMigration.completedSessionCountKey) == nil)
        #expect(defaults.object(forKey: LegacyStorageMigration.lastReviewRequestVersionKey) == nil)
    }

    @Test func 리뷰를_묻지_않았으면_횟수만_옮긴다() {
        defaults.set(1, forKey: LegacyStorageMigration.completedSessionCountKey)

        migration().run()

        #expect(reviewStore.load() == .init(completedSessionCount: 1, lastPromptedVersion: nil))
    }

    @Test func 새_저장소에_리뷰_기록이_있으면_그대로_두고_옛_키만_지운다() {
        let current = ReviewPromptStore.Record(completedSessionCount: 2, lastPromptedVersion: "2.0.0")
        reviewStore.save(current)
        defaults.set(9, forKey: LegacyStorageMigration.completedSessionCountKey)

        migration().run()

        #expect(reviewStore.load() == current)
        #expect(defaults.object(forKey: LegacyStorageMigration.completedSessionCountKey) == nil)
    }

    @Test func 옛_설정_값이_없으면_새_저장소를_만들지_않는다() {
        migration().run()

        #expect(defaults.data(forKey: "focus.soundSelection.v1") == nil)
        #expect(defaults.data(forKey: "review.promptHistory.v1") == nil)
    }
}

// MARK: - 가짜 토큰 저장소

/// 키체인 대신 메모리에 둔다.
private final class InMemoryTokenStorage: TokenStorage, @unchecked Sendable {
    private let lock = NSLock()
    private var token: AuthToken?

    func load() -> AuthToken? { lock.withLock { token } }
    func save(_ token: AuthToken?) { lock.withLock { self.token = token } }
}

/// 기기 잠금을 처음 풀기 전처럼 아무것도 쓰지 못한다.
private struct UnwritableTokenStorage: TokenStorage {
    func load() -> AuthToken? { nil }
    func save(_ token: AuthToken?) {}
}
