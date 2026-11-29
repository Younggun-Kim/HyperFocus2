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
    let targetDurationSeconds: Int
    /// 시간을 고른 방법. 홈은 추천 칩으로만 고르므로 `CHIP`이다.
    let inputMethod: String
}

struct AbandonSessionRequestDTO: Encodable, Sendable, Equatable {
    let actualDurationSeconds: Int
    /// 서버 값: `USER_ABANDONED` | `ZOMBIE_CLIENT`
    let endReason: String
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
    init(_ request: FocusSessionStart) {
        self.init(
            name: request.goal,
            targetDurationSeconds: request.targetDurationSeconds,
            inputMethod: "CHIP"
        )
    }
}

extension FocusSessionEndReason {
    /// API에 보내는 문자열. 저장 방식에 묶인 값이라 Domain이 아니라 여기 둔다.
    var apiValue: String {
        switch self {
        case .userAbandoned: "USER_ABANDONED"
        case .staleCleanup: "ZOMBIE_CLIENT"
        }
    }
}
