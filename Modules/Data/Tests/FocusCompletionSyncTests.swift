import CoreNetwork
import Domain
import Foundation
import Testing
@testable import Data

/// 세션 완료를 기기에 먼저 남기고 서버에 보내는 흐름.
struct FocusCompletionSyncTests {
    private static let okJSON = #"{"success": true, "data": {"id": "session-1"}}"#
    private static let savedAt = Date(timeIntervalSince1970: 1_770_080_400)
    private static let offline = FakeAPIService.Reply.failure(.networkError("offline"))

    /// 테스트마다 따로 쓰는 UserDefaults. 다른 테스트나 앱의 값과 섞이지 않는다.
    private let defaults: UserDefaults
    private let store: PendingCompletionStore
    private let now = LockIsolatedDate(savedAt)
    private let completion = FocusSessionCompletion(actualDurationSeconds: 1500, kind: .timerFinished)

    init() {
        let defaults = UserDefaults(suiteName: "FocusCompletionSyncTests.\(UUID().uuidString)")!
        self.defaults = defaults
        store = PendingCompletionStore(defaults: defaults)
    }

    private func makeRepository(_ replies: FakeAPIService.Reply...) -> (FocusSessionRepository, FakeAPIService) {
        let service = FakeAPIService(replies.isEmpty ? [.failure(.unknown("요청하지 않아야 한다"))] : replies)
        return (FocusSessionRepository.live(service: service, store: store, now: { [now] in now.value }), service)
    }

    private func record(
        _ sessionID: String = "session-1",
        satisfaction: String? = nil,
        ambientSound: String? = nil,
        savedAt: Date = savedAt
    ) -> PendingCompletionStore.Record {
        .init(
            sessionID: sessionID,
            actualDurationSeconds: 1500,
            completionType: "AUTO",
            satisfaction: satisfaction,
            ambientSound: ambientSound,
            savedAt: savedAt
        )
    }

    // MARK: - 끝내기

    @Test(arguments: [
        (FocusSessionCompletion.Kind.timerFinished, "AUTO"),
        (FocusSessionCompletion.Kind.savedEarly, "MANUAL"),
    ])
    func 완료는_집중한_시간과_끝낸_방법을_보내고_기기에_남기지_않는다(
        kind: FocusSessionCompletion.Kind,
        completionType: String
    ) async throws {
        let (repository, service) = makeRepository(.json(Self.okJSON))
        let completion = FocusSessionCompletion(actualDurationSeconds: 1500, kind: kind)

        let outcome = try await repository.completeSession("session-1", completion, "rain").get()

        #expect(outcome == .recorded)
        #expect(service.endpoints.count == 1)
        let endpoint = try #require(service.endpoints.first as? FocusAPI.Complete)
        #expect(endpoint.path == "/api/v1/focus/session-1/complete")
        #expect(endpoint.method == .post)
        let expected = CompleteSessionRequestDTO(
            actualDurationSeconds: 1500,
            completionType: completionType,
            saveToLog: true,
            ambientSound: "rain"
        )
        #expect(endpoint.request == expected)
        #expect(store.load().isEmpty)
    }

    @Test func 만족도를_골랐으면_완료_뒤에_서버_값으로_보낸다() async throws {
        let (repository, service) = makeRepository(.json(Self.okJSON))
        var completion = completion
        completion.satisfaction = .hyperfocus

        _ = try await repository.completeSession("session-1", completion, nil).get()

        #expect(service.endpoints.first is FocusAPI.Complete)
        let endpoint = try #require(service.endpoints.last as? FocusAPI.Rate)
        #expect(endpoint.path == "/api/v1/focus/session-1/feedback")
        #expect(endpoint.method == .post)
        #expect(endpoint.request == SessionFeedbackRequestDTO(satisfaction: "HYPERFOCUS"))
    }

    @Test func 만족도를_남기지_못해도_기록된_것으로_본다() async throws {
        let (repository, _) = makeRepository(.json(Self.okJSON), Self.offline)
        var completion = completion
        completion.satisfaction = .good

        let outcome = try await repository.completeSession("session-1", completion, nil).get()

        #expect(outcome == .recorded)
        #expect(store.load().isEmpty)
    }

    @Test func 서버에_닿지_못하면_기기에_남기고_실패로_보지_않는다() async throws {
        let (repository, _) = makeRepository(Self.offline)
        var completion = completion
        completion.satisfaction = .good

        let outcome = try await repository.completeSession("session-1", completion, "rain").get()

        #expect(outcome == .savedOnDevice)
        #expect(store.load() == [record(satisfaction: "GOOD", ambientSound: "rain")])
    }

    @Test func 서버가_거절하면_기기에_남기지_않고_실패를_돌려준다() async {
        let (repository, _) = makeRepository(.failure(.httpError(statusCode: 404, message: nil)))

        await #expect(throws: DomainError.notFound) {
            try await repository.completeSession("session-1", completion, nil).get()
        }
        #expect(store.load().isEmpty)
    }

    // MARK: - 동기화

    @Test func 남은_완료가_없으면_요청하지_않는다() async throws {
        let (repository, service) = makeRepository()

        try await repository.syncPendingCompletions().get()

        #expect(service.endpoints.isEmpty)
    }

    @Test func 오프라인에서_남긴_완료와_만족도를_다음_동기화에서_보낸다() async throws {
        store.add(record(satisfaction: "GOOD"), now: Self.savedAt)
        let (repository, service) = makeRepository(.json(Self.okJSON))

        try await repository.syncPendingCompletions().get()

        let complete = try #require(service.endpoints.first as? FocusAPI.Complete)
        #expect(complete.path == "/api/v1/focus/session-1/complete")
        let expected = CompleteSessionRequestDTO(actualDurationSeconds: 1500, completionType: "AUTO", saveToLog: true)
        #expect(complete.request == expected)
        let rate = try #require(service.endpoints.last as? FocusAPI.Rate)
        #expect(rate.request == SessionFeedbackRequestDTO(satisfaction: "GOOD"))
        #expect(store.load().isEmpty)
    }

    @Test func 오프라인에서_남긴_완료는_그때_쓴_배경음과_함께_보낸다() async throws {
        store.add(record(ambientSound: "rain"), now: Self.savedAt)
        let (repository, service) = makeRepository(.json(Self.okJSON))

        try await repository.syncPendingCompletions().get()

        let complete = try #require(service.endpoints.first as? FocusAPI.Complete)
        #expect(complete.request.ambientSound == "rain")
    }

    @Test func 하나를_보내지_못해도_나머지는_보내고_못_보낸_것만_남긴다() async {
        store.add(record("session-1"), now: Self.savedAt)
        store.add(record("session-2"), now: Self.savedAt)
        let (repository, service) = makeRepository(Self.offline, .json(Self.okJSON))

        await #expect(throws: DomainError.offline) {
            try await repository.syncPendingCompletions().get()
        }

        #expect(service.endpoints.count == 2)
        #expect(store.load() == [record("session-1")])
    }

    @Test func 서버에_없는_세션의_완료는_버린다() async throws {
        store.add(record(), now: Self.savedAt)
        let (repository, _) = makeRepository(.failure(.httpError(statusCode: 404, message: nil)))

        try await repository.syncPendingCompletions().get()

        #expect(store.load().isEmpty)
    }

    @Test func 하루가_지난_완료는_보내지_않고_버린다() async throws {
        store.add(record(), now: Self.savedAt)
        now.value = Self.savedAt.addingTimeInterval(PendingCompletionStore.maxAge + 1)
        let (repository, service) = makeRepository()

        try await repository.syncPendingCompletions().get()

        #expect(service.endpoints.isEmpty)
        #expect(store.load().isEmpty)
    }

    // MARK: - 저장소

    @Test func 같은_세션을_다시_남기면_새_값으로_바꾼다() {
        store.add(record(), now: Self.savedAt)
        store.add(record(satisfaction: "GOOD"), now: Self.savedAt)

        #expect(store.load() == [record(satisfaction: "GOOD")])
    }

    @Test func 보내는_동안_새_값으로_바뀐_완료는_지우지_않는다() {
        store.add(record(), now: Self.savedAt)
        store.add(record(satisfaction: "GOOD"), now: Self.savedAt)

        store.remove(record())
        #expect(store.load() == [record(satisfaction: "GOOD")])

        store.remove(record(satisfaction: "GOOD"))
        #expect(store.load().isEmpty)
    }

    @Test func 배경음_필드가_생기기_전에_남긴_완료도_읽는다() {
        let json = #"""
            [{
              "sessionID": "session-1",
              "actualDurationSeconds": 1500,
              "completionType": "AUTO",
              "savedAt": \#(Self.savedAt.timeIntervalSinceReferenceDate)
            }]
            """#
        defaults.set(Data(json.utf8), forKey: "focus.pendingCompletions.v1")

        #expect(store.load() == [record()])
    }

    @Test func 넘치면_오래된_것부터_버린다() {
        for index in 0...PendingCompletionStore.maxCount {
            store.add(record("session-\(index)"), now: Self.savedAt)
        }

        let records = store.load()
        #expect(records.count == PendingCompletionStore.maxCount)
        #expect(records.first?.sessionID == "session-1")
    }
}

/// 테스트가 옮길 수 있는 지금 시각.
private final class LockIsolatedDate: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: Date

    init(_ value: Date) {
        _value = value
    }

    var value: Date {
        get { lock.withLock { _value } }
        set { lock.withLock { _value = newValue } }
    }
}
