import AVFoundation
import Domain
import Observation

/// Records one story at a time, and goes on while the screen is locked. The story is in several files when it was
/// paused, which `SoundParts` puts together.
@MainActor
@Observable
public final class LiveVoiceRecorder: VoiceRecorder {
    /// AAC, which with an `.aac` file becomes a stream that is readable up to its last packet at any moment.
    nonisolated static let settings: [String: any Sendable] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 64_000,
    ]
    /// Readings without a running recorder, about a second of them, after which it is taken to have stopped by itself.
    /// A phone call stops it too, and the notice of that needs a moment to arrive.
    private static let patience = 12

    public private(set) var phase = VoiceRecorderPhase.idle
    public private(set) var elapsed = 0.0
    /// The latest loudness readings, 0 to 1, newest last.
    public private(set) var levels: [Double] = []

    @ObservationIgnored private var sound: URL?
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var failure = RecorderFailure()
    /// The seconds told before the part that is recorded now.
    @ObservationIgnored private var earlier = 0.0
    @ObservationIgnored private var missedReadings = 0
    @ObservationIgnored private var growth = GrowthWatch()
    /// These follow the part that is recorded now.
    @ObservationIgnored private var partFollowers: [Task<Void, Never>] = []
    /// These follow the whole story.
    @ObservationIgnored private var storyFollowers: [Task<Void, Never>] = []

    public init() {}

    public func start(writingTo url: URL) async throws {
        guard await AVAudioApplication.requestRecordPermission() else { throw DomainError.microphoneDenied }
        sound = url
        elapsed = 0
        levels = []
        try record()
        followStory()
    }

    public func pause() {
        guard phase == .recording else { return }
        endPart()
        phase = .paused
    }

    public func resume() throws {
        guard phase == .paused else { return }
        try record()
    }

    /// Ends the recording and returns how long it lasts.
    public func stop() -> Double {
        endPart()
        storyFollowers.forEach { $0.cancel() }
        storyFollowers = []
        sound = nil
        phase = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return elapsed
    }

    // MARK: - Parts

    private func record() throws {
        guard let sound else { throw DomainError.recordingFailed }
        do {
            // A phone call takes the session away, and it doesn't come back by itself.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true)
            let recorder = try AVAudioRecorder(url: SoundParts.next(after: sound), settings: Self.settings)
            recorder.isMeteringEnabled = true
            failure = RecorderFailure()
            recorder.delegate = failure
            guard recorder.record() else { throw DomainError.recordingFailed }
            self.recorder = recorder
        } catch {
            throw DomainError(error, otherwise: .recordingFailed)
        }
        earlier = elapsed
        missedReadings = 0
        growth = GrowthWatch()
        phase = .recording
        followPart()
    }

    private func endPart() {
        keepTime()
        partFollowers.forEach { $0.cancel() }
        partFollowers = []
        recorder?.stop()
        recorder = nil
    }

    /// The recorder stopped by itself. What it wrote is kept, and the teller is told.
    private func breakDown() {
        guard phase == .recording else { return }
        endPart()
        phase = .broken
    }

    /// A recorder that stopped by itself says 0, which must not replace the time that was told.
    private func keepTime() {
        elapsed = max(elapsed, earlier + (recorder?.currentTime ?? 0))
    }

    // MARK: - Following

    private func followPart() {
        let meter = Task { [weak self] in
            while !Task.isCancelled {
                self?.readMeter()
                try? await Task.sleep(for: .milliseconds(80))
            }
        }
        let failures = Task { [weak self, reports = failure.reports] in
            for await _ in reports { self?.breakDown() }
        }
        partFollowers = [meter, failures]
    }

    private func readMeter() {
        guard phase == .recording, let recorder else { return }
        guard recorder.isRecording else {
            missedReadings += 1
            if missedReadings >= Self.patience { breakDown() }
            return
        }
        missedReadings = 0
        keepTime()
        recorder.updateMeters()
        let loudness = pow(10, Double(recorder.averagePower(forChannel: 0)) / 40)
        levels = levels.suffix(59) + [min(1, max(0.04, loudness))]
        if growth.hasStalled(size: SoundParts.size(of: recorder.url) ?? 0, at: elapsed - earlier) { breakDown() }
    }

    private func followStory() {
        // A phone call pauses the story. The teller resumes it, since they may not be ready to go on.
        let interruptions = Task { [weak self] in
            let beginnings = NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification)
                .compactMap { $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }
                .filter { $0 == AVAudioSession.InterruptionType.began.rawValue }
            for await _ in beginnings { self?.pause() }
        }
        // The system's audio restarted, and no recorder made before that works any more.
        let resets = Task { [weak self] in
            let restarts = NotificationCenter.default
                .notifications(named: AVAudioSession.mediaServicesWereResetNotification).map { _ in }
            for await _ in restarts { self?.breakDown() }
        }
        storyFollowers = [interruptions, resets]
    }
}
