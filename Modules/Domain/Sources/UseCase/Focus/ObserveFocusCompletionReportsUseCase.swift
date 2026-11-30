import Dependencies
import DependenciesMacros

/// 세션 완료가 서버 기록에 남기까지 생긴 일을 앱 전역 이벤트로 받는다.
///
/// 완료는 집중 화면에서도, 앱이 다시 활성화될 때의 동기화에서도 보내진다. 어디서 보냈든 한 곳에서 받도록
/// App의 `RootFeature`가 이 스트림을 구독한다.
@DependencyClient
public struct ObserveFocusCompletionReportsUseCase: Sendable {
    public var execute: @Sendable () -> AsyncStream<FocusCompletionReport> = { AsyncStream { $0.finish() } }
}

extension DependencyValues {
    public var observeFocusCompletionReportsUseCase: ObserveFocusCompletionReportsUseCase {
        get { self[ObserveFocusCompletionReportsUseCase.self] }
        set { self[ObserveFocusCompletionReportsUseCase.self] = newValue }
    }
}

extension ObserveFocusCompletionReportsUseCase: DependencyKey {
    public static let liveValue = Self(
        execute: {
            @Dependency(\.focusSessionRepository) var repository
            return repository.observeCompletionReports()
        }
    )
    public static let testValue = Self()
    public static let previewValue = liveValue
}
