import Dependencies
import DependenciesMacros

/// 분석 도구로 이벤트를 보낸다.
///
/// 보내는 일은 기다리지 않는다. 결과도 돌려주지 않는다. 실패해도 화면이 할 일은 없다.
@DependencyClient
public struct AnalyticsClient: Sendable {
    public var track: @Sendable (_ event: AnalyticsEvent) -> Void
    /// 로그인한 계정. 로그아웃하면 nil을 넘긴다.
    public var setUserID: @Sendable (_ userID: String?) -> Void
    /// 이벤트가 아니라 사람에 붙는 값. 이후의 모든 이벤트를 이 값으로 나눠 볼 수 있다.
    public var setUserProperties: @Sendable (_ properties: [String: AnalyticsValue]) -> Void
}

extension AnalyticsClient {
    /// 아무 데도 보내지 않는다.
    public static let noop = Self(
        track: { _ in },
        setUserID: { _ in },
        setUserProperties: { _ in }
    )
}

extension DependencyValues {
    public var analyticsClient: AnalyticsClient {
        get { self[AnalyticsClient.self] }
        set { self[AnalyticsClient.self] = newValue }
    }
}

extension AnalyticsClient: DependencyKey {
    /// 실제로 보내는 구현은 앱 진입점이 `prepareDependencies`로 넣는다. 넣지 않은 앱(Example)은 보내지 않는다.
    public static let liveValue = noop
    /// 이벤트를 보내는 길을 지나는 테스트가 값을 넣지 않아도 실패하지 않게 한다.
    /// 무엇을 보냈는지 보는 테스트만 `track`을 바꿔 받는다.
    public static let testValue = noop
    public static let previewValue = noop
}
