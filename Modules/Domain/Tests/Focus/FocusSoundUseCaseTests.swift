import Dependencies
import Domain
import Foundation
import Testing

struct FocusSoundUseCaseTests {
    private static let campfire = FocusSound(id: "campfire", name: "Campfire", kind: .background, filePath: "/campfire.mp3")
    private static let rain = FocusSound(id: "rain", name: "Rain", kind: .background, filePath: "/rain.mp3")
    private static let beep = FocusSound(id: "beep", name: "Beep", kind: .alarm, filePath: "/beep.mp3")
    private static let bell = FocusSound(id: "bell", name: "Bell", kind: .alarm, filePath: "/bell.mp3")
    private static let catalog = FocusSoundCatalog(backgrounds: [campfire, rain], alarms: [beep, bell])

    /// 쓴 배경음으로 남긴 소리. 테스트마다 새로 만든다.
    private let used = LockIsolated<[FocusSound]>([])

    private func fetchSounds(
        catalog: Result<FocusSoundCatalog, DomainError> = .success(Self.catalog),
        selection: Result<FocusSoundSelection, DomainError>,
        recordUsed: Result<Void, DomainError> = .success(())
    ) async -> Result<FocusSounds, DomainError> {
        await withDependencies {
            $0.focusSoundRepository.fetchSounds = { catalog }
            $0.focusSoundRepository.fetchSoundSelection = { selection }
            $0.focusSoundRepository.recordUsedBackground = { [used] sound in
                used.withValue { $0.append(sound) }
                return recordUsed
            }
        } operation: {
            await FetchFocusSoundsUseCase.liveValue.execute()
        }
    }

    @Test func 고른_소리가_목록에_있으면_그_소리를_쓴다() async throws {
        let sounds = try await fetchSounds(
            selection: .success(FocusSoundSelection(backgroundID: "rain", alarmID: "bell"))
        ).get()

        #expect(sounds.backgrounds == [Self.campfire, Self.rain])
        #expect(sounds.alarms == [Self.beep, Self.bell])
        #expect(sounds.selectedBackground == Self.rain)
        #expect(sounds.selectedAlarm == Self.bell)
        #expect(used.value == [Self.rain])
    }

    @Test func 고른_적이_없으면_목록의_첫_소리를_쓴다() async throws {
        let sounds = try await fetchSounds(selection: .success(FocusSoundSelection())).get()

        #expect(sounds.selectedBackground == Self.campfire)
        #expect(sounds.selectedAlarm == Self.beep)
        // 고르지 않고 쓴 첫 소리도 쓴 배경음으로 남긴다.
        #expect(used.value == [Self.campfire])
    }

    @Test func 쓴_배경음을_남기지_못해도_목록은_돌려준다() async throws {
        let sounds = try await fetchSounds(
            selection: .success(FocusSoundSelection()),
            recordUsed: .failure(.unknown)
        ).get()

        #expect(sounds.selectedBackground == Self.campfire)
    }

    @Test func 고른_소리가_목록에서_빠졌으면_첫_소리로_돌아간다() async throws {
        let sounds = try await fetchSounds(
            selection: .success(FocusSoundSelection(backgroundID: "removed", alarmID: "removed"))
        ).get()

        #expect(sounds.selectedBackground == Self.campfire)
        #expect(sounds.selectedAlarm == Self.beep)
    }

    @Test func 고른_소리를_읽지_못해도_목록은_돌려준다() async throws {
        let sounds = try await fetchSounds(selection: .failure(.unknown)).get()

        #expect(sounds.selectedBackground == Self.campfire)
    }

    @Test func 목록이_비어_있으면_쓸_소리가_없다() async throws {
        let sounds = try await fetchSounds(
            catalog: .success(FocusSoundCatalog(backgrounds: [], alarms: [])),
            selection: .success(FocusSoundSelection(backgroundID: "rain"))
        ).get()

        #expect(sounds.selectedBackground == nil)
        #expect(sounds.selectedAlarm == nil)
        #expect(used.value.isEmpty)
    }

    @Test func 목록을_받지_못하면_저장소의_Domain_에러를_그대로_돌려준다() async {
        let result = await fetchSounds(catalog: .failure(.offline), selection: .success(FocusSoundSelection()))

        #expect(result == .failure(.offline))
        #expect(used.value.isEmpty)
    }

    @Test func 고르기와_파일_받기는_소리를_저장소에_넘긴다() async throws {
        let selected = LockIsolated<FocusSound?>(nil)
        let file = URL(filePath: "/cache/rain.mp3")

        let received = try await withDependencies {
            $0.focusSoundRepository.selectSound = { sound in
                selected.setValue(sound)
                return .success(())
            }
            $0.focusSoundRepository.recordUsedBackground = { [used] sound in
                used.withValue { $0.append(sound) }
                return .success(())
            }
            $0.focusSoundRepository.fetchSoundFile = { sound in
                sound == Self.rain ? .success(file) : .failure(.notFound)
            }
        } operation: {
            try await SelectFocusSoundUseCase.liveValue.execute(Self.rain).get()
            return try await FetchFocusSoundFileUseCase.liveValue.execute(Self.rain).get()
        }

        #expect(selected.value == Self.rain)
        #expect(used.value == [Self.rain])
        #expect(received == file)
    }

    @Test func 알람을_고르면_쓴_배경음은_그대로_둔다() async throws {
        // `recordUsedBackground`를 넣지 않았다. 부르면 테스트가 실패한다.
        try await withDependencies {
            $0.focusSoundRepository.selectSound = { _ in .success(()) }
        } operation: {
            try await SelectFocusSoundUseCase.liveValue.execute(Self.bell).get()
        }
    }

    @Test func 고른_소리를_남기지_못하면_쓴_배경음도_남기지_않는다() async {
        // `recordUsedBackground`를 넣지 않았다. 부르면 테스트가 실패한다.
        await #expect(throws: DomainError.unknown) {
            try await withDependencies {
                $0.focusSoundRepository.selectSound = { _ in .failure(.unknown) }
            } operation: {
                try await SelectFocusSoundUseCase.liveValue.execute(Self.rain).get()
            }
        }
    }
}
