import CoreNetwork
import Dependencies
import Domain
import Foundation
import os

extension FocusSoundRepository: @retroactive DependencyKey {
    public static let liveValue = live(
        service: DataNetwork.service,
        cache: SoundFileCache(),
        store: SoundSelectionStore()
    )

    /// 테스트가 가짜 `APIServiceProtocol`과 따로 만든 폴더·저장소를 넣을 수 있도록 인자로 받는다.
    static func live(
        service: any APIServiceProtocol,
        cache: SoundFileCache,
        store: SoundSelectionStore
    ) -> Self {
        Self(
            fetchSounds: {
                await service.request(SoundAPI.FetchSounds())
                    .domainResult("소리 목록 조회")
                    .map { $0.toEntity() }
            },
            fetchSoundFile: { sound in
                let pathExtension = URL(filePath: sound.filePath).pathExtension
                if let file = cache.existingFile(id: sound.id, pathExtension: pathExtension) {
                    return .success(file)
                }
                return await service.requestData(SoundAPI.FetchFile(path: sound.filePath))
                    .domainResult("소리 파일 받기")
                    .flatMap { data in
                        do {
                            return .success(try cache.save(data, id: sound.id, pathExtension: pathExtension))
                        } catch {
                            Logger.data.error("소리 파일 저장 실패: \(String(describing: error))")
                            return .failure(.unknown)
                        }
                    }
            },
            fetchSoundSelection: {
                let record = store.load()
                return .success(FocusSoundSelection(backgroundID: record.backgroundID, alarmID: record.alarmID))
            },
            selectSound: { sound in
                var record = store.load()
                switch sound.kind {
                case .background: record.backgroundID = sound.id
                case .alarm: record.alarmID = sound.id
                }
                store.save(record)
                return .success(())
            },
            fetchLastUsedBackgroundID: { .success(store.load().lastUsedBackgroundID) },
            recordUsedBackground: { sound in
                var record = store.load()
                record.lastUsedBackgroundID = sound.id
                store.save(record)
                return .success(())
            }
        )
    }
}
