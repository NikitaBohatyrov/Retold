import AVFoundation
import Observation

/// Records one story at a time to a file, and goes on while the screen is locked.
@Observable
final class AudioRecorder {
    enum Phase: Equatable { case idle, recording, paused }

    private(set) var phase = Phase.idle
    private(set) var elapsed = 0.0
    /// The latest loudness readings, 0 to 1, newest last.
    private(set) var levels: [Double] = []

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var meter: Task<Void, Never>?
    @ObservationIgnored private var interruptions: Task<Void, Never>?

    func start(writingTo url: URL) async throws {
        guard await AVAudioApplication.requestRecordPermission() else { throw DomainError.microphoneDenied }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        let recorder = try AVAudioRecorder(url: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
        ])
        recorder.isMeteringEnabled = true
        guard recorder.record() else { throw DomainError.recordingFailed }
        self.recorder = recorder
        elapsed = 0
        levels = []
        phase = .recording
        follow()
    }

    func pause() {
        guard phase == .recording else { return }
        recorder?.pause()
        phase = .paused
    }

    func resume() {
        guard phase == .paused, recorder?.record() == true else { return }
        phase = .recording
    }

    /// Ends the recording and returns how long it lasts.
    func stop() -> Double {
        let duration = recorder?.currentTime ?? elapsed
        meter?.cancel()
        interruptions?.cancel()
        recorder?.stop()
        recorder = nil
        phase = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return max(duration, elapsed)
    }

    private func follow() {
        meter = Task { [weak self] in
            while !Task.isCancelled {
                self?.readMeter()
                try? await Task.sleep(for: .milliseconds(80))
            }
        }
        // A phone call pauses the story. The teller resumes it, since they may not be ready to go on.
        interruptions = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification) {
                self?.pause()
            }
        }
    }

    private func readMeter() {
        guard phase == .recording, let recorder else { return }
        recorder.updateMeters()
        elapsed = recorder.currentTime
        let loudness = pow(10, Double(recorder.averagePower(forChannel: 0)) / 40)
        levels = levels.suffix(59) + [min(1, max(0.04, loudness))]
    }
}
