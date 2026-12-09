import Domain
import Foundation

/// 화면이 쓰는 필드만 받는다. 서버는 상태, 배경음, 평가 등도 함께 보낸다.
struct FocusSessionDTO: Decodable, Sendable, Equatable {
    let id: String
    let name: String?
    let targetDurationSeconds: Int?
    let actualDurationSeconds: Int
    let startedAt: Date
}

struct StartSessionRequestDTO: Encodable, Sendable, Equatable {
    let name: String?
    let targetDurationSeconds: Int?
    /// 시간을 고른 방법. 홈은 추천 칩으로만 고르므로 `CHIP`이다.
    let inputMethod: String
    /// 이 세션에서 쓴 배경음의 id. 모르면 보내지 않는다.
    var ambientSound: String?
    /// 기기에서 만든 세션을 올릴 때만 보낸다. 서버는 같은 값을 다시 받으면 새로 만들지 않고 있던 세션을 돌려준다.
    var clientSessionId: String?
    /// 기기에서 세션을 시작한 시각(ISO 8601, 시간대 포함). 기기에서 만든 세션을 올릴 때만 보낸다.
    /// 보내지 않으면 서버가 요청을 받은 시각을 시작으로 남긴다.
    var startedAt: String?
}

struct AbandonSessionRequestDTO: Encodable, Sendable, Equatable {
    let actualDurationSeconds: Int
    /// 서버 값: `USER_ABANDONED` | `ZOMBIE_CLIENT`
    let endReason: String
    /// 서버 값: `INTERNAL` | `EXTERNAL` | `NONE`. 사용자가 그만둔 것이 아니면 없다.
    var failReason: String?
    var ambientSound: String?
}

struct SessionTargetRequestDTO: Encodable, Sendable, Equatable {
    let targetDurationSeconds: Int
}

struct SessionProgressRequestDTO: Encodable, Sendable, Equatable {
    let actualDurationSeconds: Int
}

struct CompleteSessionRequestDTO: Encodable, Sendable, Equatable {
    let actualDurationSeconds: Int
    /// 서버 값: `AUTO`(타이머가 다 됨) | `MANUAL`(사용자가 저장)
    let completionType: String
    /// 사용자가 저장을 골라 끝낸 세션만 이 API로 오므로 항상 `true`다.
    let saveToLog: Bool
    var ambientSound: String?
}

/// 세션을 끝낸 응답. 서버가 완료로 인정했는지만 본다.
struct SessionCompletionDTO: Decodable, Sendable, Equatable {
    /// 서버 값: `COMPLETED` | `ABANDONED`(너무 짧아 완료로 인정하지 않음). 주지 않으면 인정한 것으로 본다.
    var status: String?

    var isAccepted: Bool { status == nil || status == "COMPLETED" }
}

struct SessionFeedbackRequestDTO: Encodable, Sendable, Equatable {
    /// 서버 값: `HYPERFOCUS` | `GOOD` | `DISTRACTED`
    let satisfaction: String
}

struct MilestoneDTO: Decodable, Sendable, Equatable {
    let milestoneMinute: Int
    let messageId: String
    let message: String
}

extension MilestoneDTO {
    func toEntity() -> FocusMilestone {
        FocusMilestone(id: messageId, minute: milestoneMinute, message: message)
    }
}

extension FocusSessionDTO {
    func toEntity() -> FocusSession {
        FocusSession(
            id: id,
            goal: name,
            targetDurationSeconds: targetDurationSeconds,
            actualDurationSeconds: actualDurationSeconds,
            startedAt: startedAt
        )
    }
}

extension StartSessionRequestDTO {
    private static let chipInputMethod = "CHIP"

    init(_ request: FocusSessionStart, ambientSound: String?) {
        self.init(
            name: request.goal,
            targetDurationSeconds: request.targetDurationSeconds,
            inputMethod: Self.chipInputMethod,
            ambientSound: ambientSound
        )
    }

    /// 기기에서 만들어 끝낸 세션을 서버에 만드는 요청.
    init(_ start: PendingCompletionStore.Record.LocalStart, ambientSound: String?) {
        self.init(
            name: start.name,
            targetDurationSeconds: start.targetDurationSeconds,
            inputMethod: Self.chipInputMethod,
            ambientSound: ambientSound,
            clientSessionId: start.clientSessionID,
            startedAt: start.startedAt.formatted(.iso8601)
        )
    }
}

// API에 보내는 문자열. 저장 방식에 묶인 값이라 Domain이 아니라 여기 둔다.

extension FocusSessionEndReason {
    var apiValue: String {
        switch self {
        case .userAbandoned: "USER_ABANDONED"
        case .staleCleanup: "ZOMBIE_CLIENT"
        }
    }

    var failReasonAPIValue: String? {
        switch self {
        case let .userAbandoned(reason): reason.apiValue
        case .staleCleanup: nil
        }
    }
}

extension FocusAbandonReason {
    var apiValue: String {
        switch self {
        case .mindWandered: "INTERNAL"
        case .interrupted: "EXTERNAL"
        case .discarded: "NONE"
        }
    }
}

extension FocusSessionCompletion.Kind {
    var apiValue: String {
        switch self {
        case .timerFinished: "AUTO"
        case .savedEarly: "MANUAL"
        }
    }

    init(apiValue: String) {
        self = apiValue == FocusSessionCompletion.Kind.timerFinished.apiValue ? .timerFinished : .savedEarly
    }
}

extension FocusSatisfaction {
    var apiValue: String {
        switch self {
        case .hyperfocus: "HYPERFOCUS"
        case .good: "GOOD"
        case .distracted: "DISTRACTED"
        }
    }
}
