import CoreNetwork
import Domain
import Foundation

/// 세션 완료를 기기에 먼저 남기고 서버에 보낸다.
///
/// - 서버에 닿지 못한 완료는 기기에 남겨 두었다가 다음 동기화에서 보낸다.
/// - 기기에서 만든 세션은 서버에 세션을 먼저 만들고 완료를 보낸다. 만들 때 `clientSessionId`를 함께 보내므로
///   여러 번 시도해도 세션은 하나만 생긴다.
/// - 서버가 거절한 완료(없는 세션, 잘못된 값, 이미 끝난 세션)는 다시 보내도 같으므로 버린다.
/// - 같은 완료가 두 번 가도 서버는 한 번만 남긴다. 그래서 동기화와 겹쳐도 막지 않는다.
/// - 보내는 동안 같은 세션을 새 값으로 다시 남겼으면(예: 만족도를 골라 다시 끝냄) 새 값은 지우지 않는다.
actor FocusCompletionSynchronizer {
    private typealias Record = PendingCompletionStore.Record

    private let service: any APIServiceProtocol
    private let store: PendingCompletionStore
    private let now: @Sendable () -> Date

    init(service: any APIServiceProtocol, store: PendingCompletionStore, now: @escaping @Sendable () -> Date) {
        self.service = service
        self.store = store
        self.now = now
    }

    func complete(
        _ session: FocusSession,
        _ completion: FocusSessionCompletion,
        ambientSoundID: FocusSound.ID?
    ) async -> Result<FocusCompletionOutcome, DomainError> {
        let record = Record(
            sessionID: session.id,
            actualDurationSeconds: completion.actualDurationSeconds,
            completionType: completion.kind.apiValue,
            satisfaction: completion.satisfaction?.apiValue,
            ambientSound: ambientSoundID,
            localStart: session.clientSessionID.map {
                Record.LocalStart(
                    clientSessionID: $0,
                    name: session.goal,
                    targetDurationSeconds: session.targetDurationSeconds,
                    startedAt: session.startedAt
                )
            },
            savedAt: now()
        )
        store.add(record, now: now())

        switch await send(record) {
        case .success:
            store.remove(record)
            return .success(.recorded)
        case let .failure(error) where error.isRejection:
            store.remove(record)
            return .failure(error)
        case .failure:
            // 기기에 남아 있으므로 실패가 아니다. 원본은 `send`가 로깅했다.
            return .success(.savedOnDevice)
        }
    }

    func sync() async -> Result<Void, DomainError> {
        var result: Result<Void, DomainError> = .success(())
        for record in store.loadSendable(now: now()) {
            switch await send(record) {
            case .success:
                store.remove(record)
            case let .failure(error) where error.isRejection:
                store.remove(record)
            case let .failure(error):
                // 하나가 막혀도 나머지는 보낸다.
                result = .failure(error)
            }
        }
        return result
    }

    /// 완료를 보내고, 만족도를 골랐으면 이어서 보낸다. 만족도를 남기지 못해도 세션은 이미 기록됐으므로 성공이다.
    private func send(_ record: Record) async -> Result<Void, DomainError> {
        let sessionID: String
        switch await remoteSessionID(of: record) {
        case let .success(id): sessionID = id
        case let .failure(error): return .failure(error)
        }

        let request = CompleteSessionRequestDTO(
            actualDurationSeconds: record.actualDurationSeconds,
            completionType: record.completionType,
            saveToLog: true,
            ambientSound: record.ambientSound
        )
        let result = await service.request(FocusAPI.Complete(sessionID: sessionID, request: request))
            .domainResult("집중 세션 완료")
            .map { _ in }
        guard case .success = result, let satisfaction = record.satisfaction else { return result }

        _ = await service.request(
            FocusAPI.Rate(sessionID: sessionID, request: SessionFeedbackRequestDTO(satisfaction: satisfaction))
        )
        .domainResult("집중 만족도 남기기")
        return result
    }

    /// 완료를 보낼 서버의 세션 id. 기기에서 만든 세션은 서버에 만들고 그 id를 돌려준다.
    private func remoteSessionID(of record: Record) async -> Result<String, DomainError> {
        guard FocusSession.isLocal(id: record.sessionID) else { return .success(record.sessionID) }
        // 서버에 만들 값이 없으면 다시 보내도 올릴 수 없다.
        guard let start = record.localStart else { return .failure(.invalid) }

        let request = StartSessionRequestDTO(start, ambientSound: record.ambientSound)
        return await service.request(FocusAPI.Start(request: request))
            .domainResult("기기에서 시작한 세션 올리기")
            .map(\.id)
            // 진행 중인 다른 세션이 있어 지금은 만들지 못했다. 그 세션이 끝나면 만들 수 있으므로 버리지 않는다.
            .mapError { $0 == .conflict ? .serverUnavailable : $0 }
    }
}

private extension DomainError {
    /// 서버가 요청을 받고 거절했다. 다시 보내도 결과가 같다.
    var isRejection: Bool {
        switch self {
        case .notFound, .invalid, .conflict: true
        case .offline, .serverUnavailable, .unauthorized, .signedOut, .unknown, .cancelled: false
        }
    }
}
