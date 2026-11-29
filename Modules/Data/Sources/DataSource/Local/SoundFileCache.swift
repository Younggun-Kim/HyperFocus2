import Foundation

/// 받은 소리 파일을 기기에 둔다. 캐시 폴더라 시스템이 지울 수 있고, 지워지면 다시 받는다.
struct SoundFileCache: Sendable {
    private let directory: URL

    init(
        directory: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("sounds", isDirectory: true)
    ) {
        self.directory = directory
    }

    /// 이미 받은 파일의 위치. 없으면 nil이다.
    func existingFile(id: String, pathExtension: String) -> URL? {
        let url = fileURL(id: id, pathExtension: pathExtension)
        return FileManager.default.fileExists(atPath: url.path()) ? url : nil
    }

    func save(_ data: Data, id: String, pathExtension: String) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = fileURL(id: id, pathExtension: pathExtension)
        try data.write(to: url, options: .atomic)
        return url
    }

    private func fileURL(id: String, pathExtension: String) -> URL {
        directory.appendingPathComponent(id).appendingPathExtension(pathExtension)
    }
}
