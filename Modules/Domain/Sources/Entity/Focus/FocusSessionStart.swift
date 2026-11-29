import Foundation

/// 집중 세션을 시작할 때 보내는 값.
public struct FocusSessionStart: Sendable, Equatable {
    /// 목표로 적을 수 있는 최대 글자 수
    public static let maxGoalLength = 60

    /// 앞뒤 공백을 지운 목표. 비어 있으면 없다.
    public let goal: String?
    public let targetDurationSeconds: Int

    public init(goal: String, targetDurationSeconds: Int) {
        let trimmed = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        self.goal = trimmed.isEmpty ? nil : trimmed
        self.targetDurationSeconds = targetDurationSeconds
    }
}
