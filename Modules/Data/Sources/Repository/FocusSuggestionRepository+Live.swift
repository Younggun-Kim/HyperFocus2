import CoreNetwork
import Dependencies
import Domain

// Domain의 포트에 live 구현을 붙인다. `DataModule.bootstrap()`이 직접 참조해 링크와 등록을 보장한다.
extension FocusSuggestionRepository: @retroactive DependencyKey {
    public static let liveValue = live(service: DataNetwork.service)

    /// 테스트가 가짜 `APIServiceProtocol`을 넣을 수 있도록 통신 객체를 인자로 받는다.
    static func live(service: any APIServiceProtocol) -> Self {
        Self(
            fetchGoalSuggestions: {
                await service.request(FocusAPI.FetchGoalSuggestions())
                    .domainResult("목표 추천 조회")
                    .map { $0.toEntity() }
            },
            fetchDurationSuggestions: {
                await service.request(FocusAPI.FetchDurationSuggestions())
                    .domainResult("시간 추천 조회")
                    .map { $0.map { $0.toEntity() } }
            }
        )
    }
}
