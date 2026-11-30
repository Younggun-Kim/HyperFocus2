import CoreNetwork
import Dependencies
import Domain
import Foundation

// Domain의 포트에 live 구현을 붙인다. `DataModule.bootstrap()`이 직접 참조해 링크와 등록을 보장한다.
extension PushTokenRepository: @retroactive DependencyKey {
    public static let liveValue = live(
        service: DataNetwork.service,
        store: PushTokenStore(),
        device: { .current },
        deviceID: { await DeviceInfo.vendorID }
    )

    /// - Parameters:
    ///   - device: 보낼 때마다 읽는다(앱 업데이트 후에도 최신 값).
    ///   - deviceID: 서버가 같은 기기의 토큰을 하나로 묶는 데 쓴다.
    static func live(
        service: any APIServiceProtocol,
        store: PushTokenStore,
        device: @escaping @Sendable () -> DeviceInfo,
        deviceID: @escaping @Sendable () async -> String?
    ) -> Self {
        let register: @Sendable (String) async -> Result<Void, DomainError> = { token in
            let device = device()
            let request = RegisterPushTokenRequestDTO(
                devicePushToken: token,
                deviceType: "IOS",
                deviceName: device.deviceModel,
                appVersion: device.appVersion,
                osVersion: device.osVersion,
                deviceUuid: await deviceID(),
                timezone: TimeZone.current.identifier,
                languageCode: Locale.current.identifier
            )
            return await service.request(PushTokenAPI.Register(request: request))
                .domainResult("푸시 토큰 등록")
                .map { _ in }
        }
        return Self(
            registerPushToken: { token in
                // 로그인 전이면 등록하지 못한다. 기기에 남겨 두면 계정이 정해졌을 때 등록된다.
                store.save(token)
                return await register(token)
            },
            syncPushToken: {
                guard let token = store.load() else { return .success(()) }
                return await register(token)
            }
        )
    }
}
