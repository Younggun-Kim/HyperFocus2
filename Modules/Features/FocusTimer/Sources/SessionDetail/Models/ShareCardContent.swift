import Foundation

/// 공유 카드에 적는 내용. 집중한 시간에서 문구를 정한다.
struct ShareCardContent: Equatable {
    /// 집중한 시간(예: "25 minutes"). 1분이 안 돼도 1분으로 적는다.
    let duration: String
    /// 목표 시간(예: "of 25"). 목표 시간이 없으면 nil이다.
    let target: String?
    /// 집중한 길이에 맞춘 한 줄. 짧은 세션을 깎아내리지 않는다.
    let headline: String
    /// 목표 시간 중 채운 비율(0...1). 목표 시간이 없으면 다 채운 것으로 그린다.
    let ratio: Double
    /// 사용자가 적은 목표. 적지 않았으면 nil이다.
    let goal: String?

    init(actualSeconds: Int, targetSeconds: Int, goal: String?) {
        let minutes = max(1, actualSeconds / 60)
        duration = minutes == 1 ? "1 minute" : "\(minutes) minutes"
        target = targetSeconds > 0 ? "of \(max(1, targetSeconds / 60))" : nil
        headline =
            switch actualSeconds {
            case ..<180: "Started. That's the hard part."
            case ..<600: "A short one counts."
            case ..<1500: "Stayed with it."
            default: "Full session, start to finish."
            }
        ratio = targetSeconds > 0 ? min(1, Double(actualSeconds) / Double(targetSeconds)) : 1
        let trimmedGoal = goal?.trimmingCharacters(in: .whitespaces) ?? ""
        self.goal = trimmedGoal.isEmpty ? nil : trimmedGoal
    }
}
