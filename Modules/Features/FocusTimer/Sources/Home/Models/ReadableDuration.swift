/// 초 단위 시간을 사람이 읽는 길이로 바꾼다(예: `46 minutes`, `1 hour 12 min`).
///
/// 초를 그대로 보여 주면("2764 seconds") 자기가 한 일로 느껴지지 않는다.
enum ReadableDuration {
    /// 1분보다 짧아도 `1 minute`로 보여 준다.
    static func text(seconds: Int) -> String {
        let minutes = max(1, seconds / 60)
        guard minutes >= 60 else {
            return plural(minutes, "minute")
        }
        let hourPart = plural(minutes / 60, "hour")
        let restMinutes = minutes % 60
        return restMinutes == 0 ? hourPart : "\(hourPart) \(restMinutes) min"
    }

    private static func plural(_ count: Int, _ unit: String) -> String {
        "\(count) \(unit)\(count == 1 ? "" : "s")"
    }
}
