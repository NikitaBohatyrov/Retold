import AVFoundation
import Domain
import Observation

/// Plays a stretch of a recording, so a passage can be heard as it was told.
///
/// It counts frames instead of asking `AVAudioPlayer` for a time, which is a guess in a file that has no index and can
/// be a minute off in a long story.
@MainActor
@Observable
public final class LiveVoicePlayer: VoicePlayer {
    /// What is playing: a passage, a moment or a recording, by its id.
    public private(set) var playing: String?
    public private(set) var time = 0.0

    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var clock: Task<Void, Never>?

    public init() {}

    public func play(_ id: String, from url: URL, start: Double, end: Double?) throws {
        stop()
        let file = try AVAudioFile(forReading: url)
        let rate = file.processingFormat.sampleRate
        let length = Double(file.length) / rate
        let end = min(end ?? length, length)
        guard start >= 0, end > start else { throw DomainError.notFound }

        try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try AVAudioSession.sharedInstance().setActive(true)
        let engine = AVAudioEngine()
        let voice = AVAudioPlayerNode()
        engine.attach(voice)
        engine.connect(voice, to: engine.mainMixerNode, format: file.processingFormat)
        voice.scheduleSegment(
            file, startingFrame: AVAudioFramePosition(start * rate),
            frameCount: AVAudioFrameCount((end - start) * rate), at: nil
        )
        try engine.start()
        voice.play()
        self.engine = engine
        playing = id
        time = start
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self?.tick(voice, from: start, until: end)
            }
        }
    }

    public func stop() {
        clock?.cancel()
        clock = nil
        engine?.stop()
        engine = nil
        playing = nil
    }

    private func tick(_ voice: AVAudioPlayerNode, from start: Double, until end: Double) {
        // Another task may have started the next stretch while this one was waiting.
        guard let engine, voice.engine === engine else { return }
        // Unplugged headphones and phone calls stop the engine.
        guard engine.isRunning else { return stop() }
        if let now = voice.lastRenderTime, let played = voice.playerTime(forNodeTime: now) {
            time = max(start, start + Double(played.sampleTime) / played.sampleRate)
        }
        if time >= end { stop() }
    }
}
