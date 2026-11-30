/// 분석 도구에 보내는 이벤트 하나.
///
/// 이름과 속성 키는 대시보드가 읽는 값이라 바꾸면 이전 데이터와 이어지지 않는다.
/// 이벤트는 보내는 모듈이 `AnalyticsEvent`의 extension으로 정의한다.
public struct AnalyticsEvent: Equatable, Sendable {
    public let name: String
    public let properties: [String: AnalyticsValue]

    public init(_ name: String, properties: [String: AnalyticsValue] = [:]) {
        self.name = name
        self.properties = properties
    }
}
