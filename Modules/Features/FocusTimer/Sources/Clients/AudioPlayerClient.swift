import AVFoundation
import ComposableArchitecture
import Foundation

/// 기기에 받은 소리 파일을 재생한다. 배경음과 알람은 따로 나서 겹쳐 들릴 수 있다.
@DependencyClient
struct AudioPlayerClient: Sendable {
    /// 배경음을 끝없이 되풀이해 튼다. 같은 파일을 이미 틀고 있으면 그대로 둔다.
    var playBackground: @Sendable (_ file: URL) async throws -> Void
    var stopBackground: @Sendable () async -> Void
    /// 알람을 한 번 울린다.
    var playAlarm: @Sendable (_ file: URL) async throws -> Void
    var stopAll: @Sendable () async -> Void
}

extension DependencyValues {
    var audioPlayer: AudioPlayerClient {
        get { self[AudioPlayerClient.self] }
        set { self[AudioPlayerClient.self] = newValue }
    }
}

extension AudioPlayerClient: DependencyKey {
    static let liveValue: Self = {
        let background = AudioPlayer()
        let alarm = AudioPlayer()
        return Self(
            playBackground: { try await background.play(file: $0, loops: true) },
            stopBackground: { await background.stop() },
            playAlarm: { try await alarm.play(file: $0, loops: false) },
            stopAll: {
                await background.stop()
                await alarm.stop()
            }
        )
    }()
    static let testValue = Self()
    static let previewValue = Self(
        playBackground: { _ in },
        stopBackground: {},
        playAlarm: { _ in },
        stopAll: {}
    )
}

private actor AudioPlayer {
    private var player: AVAudioPlayer?

    func play(file: URL, loops: Bool) throws {
        if let player, player.url == file, player.isPlaying { return }

        // 무음 스위치가 켜져 있어도 들리게 한다. 사용자가 직접 고른 소리다.
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try AVAudioSession.sharedInstance().setActive(true)

        player?.stop()
        let newPlayer = try AVAudioPlayer(contentsOf: file)
        newPlayer.numberOfLoops = loops ? -1 : 0
        newPlayer.play()
        player = newPlayer
    }

    func stop() {
        player?.stop()
        player = nil
    }
}
