import AVFoundation
import Observation

/// Plays a stretch of a recording, so a passage can be heard as it was told.
@Observable
final class AudioPlayer {
    /// What is playing: a passage, a moment or a recording, by its id.
    private(set) var playing: String?
    private(set) var time = 0.0

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var clock: Task<Void, Never>?

    func play(_ id: String, from url: URL, start: Double = 0, end: Double? = nil) throws {
        stop()
        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try AVAudioSession.sharedInstance().setActive(true)
        let player = try AVAudioPlayer(contentsOf: url)
        player.currentTime = start
        guard player.play() else { throw DomainError.notFound }
        self.player = player
        playing = id
        time = start
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self?.tick(until: end)
            }
        }
    }

    func stop() {
        clock?.cancel()
        player?.stop()
        player = nil
        playing = nil
    }

    private func tick(until end: Double?) {
        guard let player else { return }
        time = player.currentTime
        if !player.isPlaying || end.map({ time >= $0 }) == true { stop() }
    }
}
