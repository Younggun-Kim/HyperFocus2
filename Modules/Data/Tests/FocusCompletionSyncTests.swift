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
    private static let session = FocusSession(id: "session-1", startedAt: savedAt)

    /// 서버에 닿지 못해 기기에서 만든 세션.
    private static let localUUID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    private static let localSession = FocusSession.local(
        FocusSessionStart(goal: "Reading", targetDurationSeconds: 1500),
        uuid: localUUID,
        startedAt: Date(timeIntervalSince1970: 1_770_080_400)  // 2026-02-03T01:00:00Z
    )
    private static let localStart = PendingCompletionStore.Record.LocalStart(
        clientSessionID: localUUID.uuidString,
        name: "Reading",
        targetDurationSeconds: 1500,
        startedAt: localSession.startedAt
    )
    /// 기기에서 만든 세션을 올렸을 때 서버가 돌려주는 세션.
    private static let createdJSON = FakeAPIService.Reply.json(
        #"""
        {"success": true, "data": {
          "id": "server-1",
          "name": "Reading",
          "targetDurationSeconds": 1500,
          "actualDurationSeconds": 0,
          "startedAt": "2026-02-03T01:00:00Z"
        }}
        """#
    )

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
        localStart: PendingCompletionStore.Record.LocalStart? = nil,
        savedAt: Date = savedAt
    ) -> PendingCompletionStore.Record {
        .init(
            sessionID: sessionID,
            actualDurationSeconds: 1500,
            targetDurationSeconds: localStart?.targetDurationSeconds,
            completionType: "AUTO",
            satisfaction: satisfaction,
            ambientSound: ambientSound,
            localStart: localStart,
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

        let outcome = try await repository.completeSession(Self.session, completion, "rain").get()

        #expect(outcome == .recorded(accepted: true))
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

        _ = try await repository.completeSession(Self.session, completion, nil).get()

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

        let outcome = try await repository.completeSession(Self.session, completion, nil).get()

        #expect(outcome == .recorded(accepted: true))
        #expect(store.load().isEmpty)
    }

    @Test func 서버에_닿지_못하면_기기에_남기고_실패로_보지_않는다() async throws {
        let (repository, _) = makeRepository(Self.offline)
        var completion = completion
        completion.satisfaction = .good

        let outcome = try await repository.completeSession(Self.session, completion, "rain").get()

        #expect(outcome == .savedOnDevice)
        #expect(store.load() == [record(satisfaction: "GOOD", ambientSound: "rain")])
    }

    @Test func 서버가_거절하면_기기에_남기지_않고_실패를_돌려준다() async {
        let (repository, _) = makeRepository(.failure(.httpError(statusCode: 404, message: nil)))

        await #expect(throws: DomainError.notFound) {
            try await repository.completeSession(Self.session, completion, nil).get()
        }
        #expect(store.load().isEmpty)
    }

    // MARK: - 생긴 일 알리기

    /// 지금까지 알린 것을 모은다. 스트림을 끝내지 않으므로 받은 수만큼만 읽는다.
    private func reports(_ stream: AsyncStream<FocusCompletionReport>, count: Int) async -> [FocusCompletionReport] {
        var reports: [FocusCompletionReport] = []
        for await report in stream.prefix(count) {
            reports.append(report)
        }
        return reports
    }

    @Test(arguments: [
        (#"{"success": true, "data": {"status": "COMPLETED"}}"#, true),
        (#"{"success": true, "data": {"status": "ABANDONED"}}"#, false),
    ])
    func 서버에_남으면_서버가_완료로_인정했는지_돌려주고_알린다(json: String, accepted: Bool) async throws {
        let (repository, _) = makeRepository(.json(json))
        let stream = repository.observeCompletionReports()
        let session = FocusSession(id: "session-1", targetDurationSeconds: 1500, startedAt: Self.savedAt)

        let outcome = try await repository.completeSession(session, completion, nil).get()

        #expect(outcome == .recorded(accepted: accepted))
        let expected = FocusCompletionReport(
            sessionID: "session-1",
            actualDurationSeconds: 1500,
            targetDurationSeconds: 1500,
            kind: .timerFinished,
            event: .recorded(accepted: accepted)
        )
        #expect(await reports(stream, count: 1) == [expected])
    }

    @Test func 서버에_닿지_못하면_이유와_기기에_남은_수를_알린다() async throws {
        store.add(record("session-0"), now: Self.savedAt)
        let (repository, _) = makeRepository(Self.offline)
        let stream = repository.observeCompletionReports()

        _ = try await repository.completeSession(Self.session, completion, nil).get()

        let expected = FocusCompletionReport(
            sessionID: "session-1",
            actualDurationSeconds: 1500,
            targetDurationSeconds: nil,
            kind: .timerFinished,
            event: .deferred(reason: .offline, pendingCount: 2)
        )
        #expect(await reports(stream, count: 1) == [expected])
    }

    @Test func 동기화는_버린_것과_나중에_보낸_것을_알린다() async throws {
        let expiredAt = Self.savedAt.addingTimeInterval(-PendingCompletionStore.maxAge)
        store.add(record("session-old", savedAt: expiredAt), now: expiredAt)
        store.add(record("session-1"), now: Self.savedAt)
        now.value = Self.savedAt.addingTimeInterval(600)
        let (repository, _) = makeRepository(.json(Self.okJSON))
        let stream = repository.observeCompletionReports()

        try await repository.syncPendingCompletions().get()

        let events = await reports(stream, count: 2).map { [$0.sessionID: $0.event] }
        #expect(events == [
            ["session-old": .dropped(.expired)],
            ["session-1": .synced(accepted: true, delaySeconds: 600)],
        ])
    }

    @Test func 서버가_거절한_완료는_버렸다고_알린다() async throws {
        store.add(record("session-1"), now: Self.savedAt)
        let (repository, _) = makeRepository(.failure(.httpError(statusCode: 404, message: nil)))
        let stream = repository.observeCompletionReports()

        _ = await repository.syncPendingCompletions()

        #expect(await reports(stream, count: 1).map(\.event) == [.dropped(.rejected)])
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

    // MARK: - 기기에서 만든 세션

    @Test func 기기에서_만든_세션을_끝내면_서버에_세션을_만들고_완료와_만족도를_보낸다() async throws {
        let (repository, service) = makeRepository(Self.createdJSON, .json(Self.okJSON))
        var completion = completion
        completion.satisfaction = .good

        let outcome = try await repository.completeSession(Self.localSession, completion, "rain").get()

        #expect(outcome == .recorded(accepted: true))
        #expect(service.endpoints.count == 3)
        let start = try #require(service.endpoints[0] as? FocusAPI.Start)
        let expected = StartSessionRequestDTO(
            name: "Reading",
            targetDurationSeconds: 1500,
            inputMethod: "CHIP",
            ambientSound: "rain",
            clientSessionId: "11111111-2222-3333-4444-555555555555",
            startedAt: "2026-02-03T01:00:00Z"
        )
        #expect(start.request == expected)
        // 완료와 만족도는 서버가 돌려준 세션에 보낸다.
        let complete = try #require(service.endpoints[1] as? FocusAPI.Complete)
        #expect(complete.path == "/api/v1/focus/server-1/complete")
        #expect(complete.request.actualDurationSeconds == 1500)
        let rate = try #require(service.endpoints[2] as? FocusAPI.Rate)
        #expect(rate.path == "/api/v1/focus/server-1/feedback")
        #expect(store.load().isEmpty)
    }

    @Test func 서버가_만든_세션을_시작할_때는_기기_세션의_값을_싣지_않는다() throws {
        let request = StartSessionRequestDTO(FocusSessionStart(goal: "", targetDurationSeconds: 300), ambientSound: nil)

        let body = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]

        #expect(body?.keys.contains("clientSessionId") == false)
        #expect(body?.keys.contains("startedAt") == false)
    }

    @Test func 기기에서_만든_세션을_올리지_못하면_기기에_남겼다가_다음_동기화에서_올린다() async throws {
        let (offlineRepository, _) = makeRepository(Self.offline)

        let outcome = try await offlineRepository.completeSession(Self.localSession, completion, nil).get()

        #expect(outcome == .savedOnDevice)
        #expect(store.load() == [record(Self.localSession.id, localStart: Self.localStart)])

        let (repository, service) = makeRepository(Self.createdJSON, .json(Self.okJSON))
        try await repository.syncPendingCompletions().get()

        let start = try #require(service.endpoints.first as? FocusAPI.Start)
        #expect(start.request.clientSessionId == Self.localUUID.uuidString)
        #expect(start.request.startedAt == "2026-02-03T01:00:00Z")
        let complete = try #require(service.endpoints.last as? FocusAPI.Complete)
        #expect(complete.path == "/api/v1/focus/server-1/complete")
        #expect(store.load().isEmpty)
    }

    @Test func 세션은_만들었지만_완료를_보내지_못하면_남겨_두고_같은_값으로_다시_올린다() async throws {
        let (repository, service) = makeRepository(Self.createdJSON, Self.offline, Self.createdJSON, .json(Self.okJSON))

        let outcome = try await repository.completeSession(Self.localSession, completion, nil).get()

        #expect(outcome == .savedOnDevice)
        #expect(store.load().count == 1)

        try await repository.syncPendingCompletions().get()

        let starts = service.endpoints.compactMap { $0 as? FocusAPI.Start }
        #expect(starts.count == 2)
        #expect(starts[0].request == starts[1].request)
        #expect(store.load().isEmpty)
    }

    @Test func 진행_중인_다른_세션에_막혀_만들지_못한_세션은_버리지_않는다() async throws {
        let (repository, _) = makeRepository(.failure(.httpError(statusCode: 409, message: nil)))

        let outcome = try await repository.completeSession(Self.localSession, completion, nil).get()

        #expect(outcome == .savedOnDevice)
        #expect(store.load().count == 1)
    }

    @Test func 서버가_만들기를_거절한_세션은_버린다() async {
        let (repository, service) = makeRepository(.failure(.httpError(statusCode: 400, message: nil)))

        await #expect(throws: DomainError.invalid(statusCode: 400)) {
            try await repository.completeSession(Self.localSession, completion, nil).get()
        }
        #expect(service.endpoints.count == 1)
        #expect(store.load().isEmpty)
    }

    @Test func 서버에_만들_값이_없는_기기_세션의_완료는_보내지_않고_버렸다고_알린다() async throws {
        store.add(record(Self.localSession.id), now: Self.savedAt)
        let (repository, service) = makeRepository()
        let stream = repository.observeCompletionReports()

        try await repository.syncPendingCompletions().get()

        #expect(service.endpoints.isEmpty)
        #expect(store.load().isEmpty)
        #expect(await reports(stream, count: 1).map(\.event) == [.dropped(.missingStart)])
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

    @Test func 배경음과_기기_세션_필드가_생기기_전에_남긴_완료도_읽는다() {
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
