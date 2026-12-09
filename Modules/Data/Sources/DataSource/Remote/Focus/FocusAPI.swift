import CoreNetwork

/// 집중 세션 API. 이 enum은 이름 공간이고, API 하나가 타입 하나다.
enum FocusAPI {
    private static let path = "/api/v1/focus"

    // MARK: - 추천

    /// 지난 기록에서 뽑은 목표 추천
    struct FetchGoalSuggestions: APIEndpoint, Equatable {
        typealias Response = GoalSuggestionsResponseDTO

        var path: String { "\(FocusAPI.path)/suggestions" }
        var method: HTTPMethod { .get }
    }

    /// 고를 수 있는 집중 시간
    struct FetchDurationSuggestions: APIEndpoint, Equatable {
        typealias Response = [DurationSuggestionDTO]

        var path: String { "\(FocusAPI.path)/suggestions/default" }
        var method: HTTPMethod { .get }
    }

    // MARK: - 세션

    struct Start: APIEndpoint, Equatable {
        typealias Response = FocusSessionDTO

        let request: StartSessionRequestDTO

        var path: String { "\(FocusAPI.path)/start" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    struct FetchCurrent: APIEndpoint, Equatable {
        typealias Response = FocusSessionDTO

        var path: String { "\(FocusAPI.path)/current" }
        var method: HTTPMethod { .get }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Abandon: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let sessionID: String
        let request: AbandonSessionRequestDTO

        var path: String { "\(FocusAPI.path)/\(sessionID)/abandon" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Pause: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let sessionID: String

        var path: String { "\(FocusAPI.path)/\(sessionID)/pause" }
        var method: HTTPMethod { .post }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Resume: APIEndpoint, Equatable {
        typealias Response = FocusSessionDTO

        let sessionID: String

        var path: String { "\(FocusAPI.path)/\(sessionID)/resume" }
        var method: HTTPMethod { .post }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct ChangeTarget: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let sessionID: String
        let request: SessionTargetRequestDTO

        var path: String { "\(FocusAPI.path)/\(sessionID)/target" }
        var method: HTTPMethod { .patch }
        var body: (any Encodable & Sendable)? { request }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct RecordProgress: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let sessionID: String
        let request: SessionProgressRequestDTO

        var path: String { "\(FocusAPI.path)/\(sessionID)/progress" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    struct Complete: APIEndpoint, Equatable {
        typealias Response = SessionCompletionDTO

        let sessionID: String
        let request: CompleteSessionRequestDTO

        var path: String { "\(FocusAPI.path)/\(sessionID)/complete" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Rate: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        let sessionID: String
        let request: SessionFeedbackRequestDTO

        var path: String { "\(FocusAPI.path)/\(sessionID)/feedback" }
        var method: HTTPMethod { .post }
        var body: (any Encodable & Sendable)? { request }
    }

    /// 집중한 시간이 `minute`분에 닿았을 때 보여 줄 응원
    struct FetchMilestone: APIEndpoint, Equatable {
        typealias Response = MilestoneDTO

        let sessionID: String
        let minute: Int

        var path: String { "\(FocusAPI.path)/\(sessionID)/milestone" }
        var method: HTTPMethod { .get }
        var query: [String: String] { ["milestoneMinute": String(minute)] }
    }

    struct FetchClaimable: APIEndpoint, Equatable {
        typealias Response = [FocusSessionDTO]

        var path: String { "\(FocusAPI.path)/claimable" }
        var method: HTTPMethod { .get }
    }

    /// 응답 본문은 쓰지 않는다. 성공 여부만 본다.
    struct Claim: APIEndpoint, Equatable {
        typealias Response = FocusSessionDTO

        let sessionID: String

        var path: String { "\(FocusAPI.path)/\(sessionID)/claim" }
        var method: HTTPMethod { .post }
    }
}
