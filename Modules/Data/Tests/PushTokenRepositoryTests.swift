import CoreNetwork
import Domain
import Foundation
import Testing
@testable import Data

struct PushTokenRepositoryTests {
    private static let okJSON = #"{"success": true, "data": {"id": "1"}}"#
    private let device = DeviceInfo(appVersion: "1.2.0", deviceModel: "iPhone17,1", osVersion: "18.0.0")
    /// 테스트마다 따로 쓰는 UserDefaults. 다른 테스트나 앱의 값과 섞이지 않는다.
    private let store = PushTokenStore(defaults: UserDefaults(suiteName: "PushTokenRepositoryTests.\(UUID().uuidString)")!)

    private func makeRepository(_ reply: FakeAPIService.Reply) -> (PushTokenRepository, FakeAPIService) {
        let service = FakeAPIService(reply)
        let repository = PushTokenRepository.live(
            service: service,
            store: store,
            device: { [device] in device },
            deviceID: { "device-1" }
        )
        return (repository, service)
    }

    @Test func 토큰을_기기_정보와_함께_등록하고_기기에_남긴다() async throws {
        let (repository, service) = makeRepository(.json(Self.okJSON))

        try await repository.registerPushToken("abc123").get()

        let endpoint = try #require(service.endpoints.first as? PushTokenAPI.Register)
        #expect(endpoint.path == "/api/v1/device-tokens")
        #expect(endpoint.method == .post)
        #expect(endpoint.requiresAuth)
        #expect(endpoint.request.devicePushToken == "abc123")
        #expect(endpoint.request.deviceType == "IOS")
        #expect(endpoint.request.deviceName == "iPhone17,1")
        #expect(endpoint.request.appVersion == "1.2.0")
        #expect(endpoint.request.osVersion == "18.0.0")
        #expect(endpoint.request.deviceUuid == "device-1")
        #expect(store.load() == "abc123")
    }

    @Test func 등록하지_못해도_토큰은_기기에_남아_다음에_다시_등록된다() async throws {
        let (offline, _) = makeRepository(.failure(.networkError("offline")))
        await #expect(throws: DomainError.offline) {
            try await offline.registerPushToken("abc123").get()
        }

        let (repository, service) = makeRepository(.json(Self.okJSON))
        try await repository.syncPushToken().get()

        let endpoint = try #require(service.endpoints.first as? PushTokenAPI.Register)
        #expect(endpoint.request.devicePushToken == "abc123")
    }

    @Test func 남은_토큰이_없으면_요청하지_않는다() async throws {
        let (repository, service) = makeRepository(.failure(.unknown("요청하지 않아야 한다")))

        try await repository.syncPushToken().get()

        #expect(service.endpoints.isEmpty)
    }
}
