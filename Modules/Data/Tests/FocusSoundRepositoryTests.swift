import CoreNetwork
import Domain
import Foundation
import Testing
@testable import Data

struct FocusSoundRepositoryTests {
    private static let soundsJSON = #"""
        {
          "success": true,
          "data": {
            "alarms": [
              {
                "id": "lets-go",
                "name": "Let's Go",
                "nameKo": "렛츠고",
                "type": "alarm",
                "url": "/api/v1/sounds/file/digital-beep.mp3",
                "description": "Energetic alarm sound",
                "durationSeconds": 2,
                "premium": false
              }
            ],
            "backgrounds": [
              {
                "id": "campfire",
                "name": "Campfire",
                "type": "background",
                "url": "/api/v1/sounds/file/cafe-ambience.mp3"
              }
            ]
          }
        }
        """#
    private static let campfire = FocusSound(
        id: "campfire",
        name: "Campfire",
        kind: .background,
        filePath: "/api/v1/sounds/file/cafe-ambience.mp3"
    )
    private static let alarm = FocusSound(
        id: "lets-go",
        name: "Let's Go",
        detail: "Energetic alarm sound",
        kind: .alarm,
        filePath: "/api/v1/sounds/file/digital-beep.mp3"
    )

    /// 테스트마다 따로 쓰는 폴더와 저장소
    private let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("FocusSoundRepositoryTests-\(UUID().uuidString)", isDirectory: true)
    private let defaults = UserDefaults(suiteName: "FocusSoundRepositoryTests.\(UUID().uuidString)")!

    private func makeRepository(_ service: FakeAPIService) -> FocusSoundRepository {
        .live(
            service: service,
            cache: SoundFileCache(directory: directory),
            store: SoundSelectionStore(defaults: defaults)
        )
    }

    // MARK: - 목록

    @Test func 소리_목록을_종류별_Entity로_바꾼다() async throws {
        let service = FakeAPIService(.json(Self.soundsJSON))

        let catalog = try await makeRepository(service).fetchSounds().get()

        #expect(catalog == FocusSoundCatalog(backgrounds: [Self.campfire], alarms: [Self.alarm]))
        let endpoint = try #require(service.endpoints.first as? SoundAPI.FetchSounds)
        #expect(endpoint.path == "/api/v1/sounds")
        #expect(endpoint.method == .get)
    }

    @Test func 통신_에러는_Domain_에러로_바꿔_돌려준다() async {
        let repository = makeRepository(FakeAPIService(.failure(APIError.networkError("offline"))))

        await #expect(throws: DomainError.offline) {
            try await repository.fetchSounds().get()
        }
    }

    // MARK: - 파일

    @Test func 소리_파일을_받아_기기에_두고_그_위치를_돌려준다() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let service = FakeAPIService(.json("mp3-bytes"))

        let file = try await makeRepository(service).fetchSoundFile(Self.campfire).get()

        #expect(file.lastPathComponent == "campfire.mp3")
        #expect(try Data(contentsOf: file) == Data("mp3-bytes".utf8))
        let endpoint = try #require(service.endpoints.first as? SoundAPI.FetchFile)
        #expect(endpoint.path == "/api/v1/sounds/file/cafe-ambience.mp3")
        #expect(endpoint.method == .get)
    }

    @Test func 이미_받은_파일은_다시_받지_않는다() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let service = FakeAPIService(.json("mp3-bytes"))
        let repository = makeRepository(service)

        let first = try await repository.fetchSoundFile(Self.campfire).get()
        let second = try await repository.fetchSoundFile(Self.campfire).get()

        #expect(first == second)
        #expect(service.endpoints.count == 1)
    }

    @Test func 파일을_받지_못하면_Domain_에러를_돌려주고_다음에_다시_받는다() async throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let service = FakeAPIService(.failure(APIError.httpError(statusCode: 404, message: nil)), .json("mp3-bytes"))
        let repository = makeRepository(service)

        await #expect(throws: DomainError.notFound) {
            try await repository.fetchSoundFile(Self.campfire).get()
        }
        _ = try await repository.fetchSoundFile(Self.campfire).get()

        #expect(service.endpoints.count == 2)
    }

    // MARK: - 고른 소리

    @Test func 고른_적이_없으면_빈_값을_돌려준다() async throws {
        let selection = try await makeRepository(FakeAPIService(.json("{}"))).fetchSoundSelection().get()

        #expect(selection == FocusSoundSelection())
    }

    @Test func 배경음과_알람은_따로_남고_다시_열어도_남아_있다() async throws {
        let repository = makeRepository(FakeAPIService(.json("{}")))

        try await repository.selectSound(Self.campfire).get()
        try await repository.selectSound(Self.alarm).get()

        // 같은 저장소를 보는 새 Repository로 읽는다.
        let selection = try await makeRepository(FakeAPIService(.json("{}"))).fetchSoundSelection().get()
        #expect(selection == FocusSoundSelection(backgroundID: "campfire", alarmID: "lets-go"))
    }
}
