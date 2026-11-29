import Domain

struct RestDTO: Decodable, Sendable, Equatable {
    let id: String
    let targetDurationSeconds: Int
    let actualDurationSeconds: Int
    let canExtend: Bool
}

struct RestExtensionDTO: Decodable, Sendable, Equatable {
    let targetDurationSeconds: Int
    let canExtend: Bool
}

struct StartRestRequestDTO: Encodable, Sendable, Equatable {
    let focusSessionId: String
    let targetDurationSeconds: Int
}

struct CompleteRestRequestDTO: Encodable, Sendable, Equatable {
    let actualDurationSeconds: Int
}

extension RestDTO {
    func toEntity() -> FocusRest {
        FocusRest(
            id: id,
            targetDurationSeconds: targetDurationSeconds,
            actualDurationSeconds: actualDurationSeconds,
            canExtend: canExtend
        )
    }
}

extension RestExtensionDTO {
    func toEntity() -> FocusRestExtension {
        FocusRestExtension(targetDurationSeconds: targetDurationSeconds, canExtend: canExtend)
    }
}
