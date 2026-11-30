import CoreNetwork
import Domain
import Foundation

/// 세션 완료를 기기에 먼저 남기고 서버에 보낸다.
///
/// - 서버에 닿지 못한 완료는 기기에 남겨 두었다가 다음 동기화에서 보낸다.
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
        sessionID: FocusSession.ID,
        _ completion: FocusSessionCompletion,
        ambientSoundID: FocusSound.ID?
    ) async -> Result<FocusCompletionOutcome, DomainError> {
        let record = Record(
            sessionID: sessionID,
            actualDurationSeconds: completion.actualDurationSeconds,
            completionType: completion.kind.apiValue,
            satisfaction: completion.satisfaction?.apiValue,
            ambientSound: ambientSoundID,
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
        let request = CompleteSessionRequestDTO(
            actualDurationSeconds: record.actualDurationSeconds,
            completionType: record.completionType,
            saveToLog: true,
            ambientSound: record.ambientSound
        )
        let result = await service.request(FocusAPI.Complete(sessionID: record.sessionID, request: request))
            .domainResult("집중 세션 완료")
            .map { _ in }
        guard case .success = result, let satisfaction = record.satisfaction else { return result }

        _ = await service.request(
            FocusAPI.Rate(sessionID: record.sessionID, request: SessionFeedbackRequestDTO(satisfaction: satisfaction))
        )
        .domainResult("집중 만족도 남기기")
        return result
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
