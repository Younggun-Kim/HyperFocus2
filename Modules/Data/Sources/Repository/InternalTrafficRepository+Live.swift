import Dependencies
import Domain

extension InternalTrafficRepository: @retroactive DependencyKey {
    public static let liveValue = live(store: InternalTesterStore(), isInternalBuild: false)

    /// - Parameter isInternalBuild: 개발 빌드, 시뮬레이터, TestFlight처럼 실사용자가 아닌 빌드다.
    static func live(store: InternalTesterStore, isInternalBuild: Bool) -> Self {
        Self(
            isInternalTraffic: {
                isInternalBuild || store.load()
            },
            toggleInternalTester: {
                let isInternalTester = !store.load()
                store.save(isInternalTester)
                return .success(isInternalBuild || isInternalTester)
            }
        )
    }
}
