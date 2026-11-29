import CoreNetwork

enum SoundAPI {
    private static let path = "/api/v1/sounds"

    /// 고를 수 있는 배경음과 알람
    struct FetchSounds: APIEndpoint, Equatable {
        typealias Response = SoundListDTO

        var path: String { SoundAPI.path }
        var method: HTTPMethod { .get }
    }

    /// 소리 파일. 봉투 없이 파일 그대로 오므로 `requestData`로 받는다.
    struct FetchFile: APIEndpoint, Equatable {
        typealias Response = EmptyResponse

        /// 목록이 알려 준 파일 경로(예: `/api/v1/sounds/file/campfire.mp3`)
        let path: String

        var method: HTTPMethod { .get }
    }
}
