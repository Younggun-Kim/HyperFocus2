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

/// 이벤트 속성과 사용자 속성에 실을 수 있는 값.
public enum AnalyticsValue: Equatable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)

    /// 분석 도구의 SDK에 넘기는 값
    public var rawValue: any Sendable {
        switch self {
        case let .string(value): value
        case let .int(value): value
        case let .double(value): value
        case let .bool(value): value
        }
    }
}

extension AnalyticsValue: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self = .string(value)
    }
}

extension AnalyticsValue: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self = .int(value)
    }
}

extension AnalyticsValue: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) {
        self = .double(value)
    }
}

extension AnalyticsValue: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

extension [String: AnalyticsValue] {
    /// 값이 없는 속성은 키째 뺀다. 빈 값으로 보내면 "없음"과 구분되지 않는다.
    public init(compacting properties: [String: AnalyticsValue?]) {
        self = properties.compactMapValues { $0 }
    }
}
