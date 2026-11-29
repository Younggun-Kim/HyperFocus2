import Domain

struct SoundListDTO: Decodable, Sendable, Equatable {
    let alarms: [SoundDTO]
    let backgrounds: [SoundDTO]
}

struct SoundDTO: Decodable, Sendable, Equatable {
    let id: String
    let name: String
    let description: String?
    /// 파일 경로. 서버 주소 뒤에 붙여 받는다.
    let url: String
}

extension SoundListDTO {
    /// 종류는 응답의 어느 목록에 있었는지로 정한다.
    func toEntity() -> FocusSoundCatalog {
        FocusSoundCatalog(
            backgrounds: backgrounds.map { $0.toEntity(kind: .background) },
            alarms: alarms.map { $0.toEntity(kind: .alarm) }
        )
    }
}

extension SoundDTO {
    func toEntity(kind: FocusSound.Kind) -> FocusSound {
        FocusSound(id: id, name: name, detail: description ?? "", kind: kind, filePath: url)
    }
}
