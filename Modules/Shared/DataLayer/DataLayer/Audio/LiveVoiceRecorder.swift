import AVFoundation
import Domain
import Observation

/// Records one story at a time, and goes on while the screen is locked. The story is in several files when it was
/// paused, which `SoundParts` puts together.
@MainActor
@Observable
public final class LiveVoiceRecorder: VoiceRecorder {
    /// Readings without a running recorder, about a second of them, after which it is taken to have stopped by itself.
    /// A phone call stops it too, and the notice of that needs a moment to arrive.
    private static let patience = 12
    /// How often a story tries to go on after the phone rang, about a second apart.
    private static let attempts = 10

    public private(set) var phase = VoiceRecorderPhase.idle
    public private(set) var elapsed = 0.0
    /// The latest loudness readings, 0 to 1, newest last.
    public private(set) var levels: [Double] = []

    @ObservationIgnored private var sound: URL?
    @ObservationIgnored private var recorder: (any PartRecorder)?
    @ObservationIgnored private let device: RecordingDevice
    /// The seconds told before the part that is recorded now.
    @ObservationIgnored private var earlier = 0.0
    @ObservationIgnored private var missedReadings = 0
    /// When something else took the microphone, until the story goes on.
    @ObservationIgnored private var interruptedAt: ContinuousClock.Instant?
    @ObservationIgnored private var growth = GrowthWatch()
    /// These follow the part that is recorded now.
    @ObservationIgnored private var partFollowers: [Task<Void, Never>] = []
    /// These follow the whole story.
    @ObservationIgnored private var storyFollowers: [Task<Void, Never>] = []

    public convenience init() {
        self.init(device: .live)
    }

    init(device: RecordingDevice) {
        self.device = device
    }

    public func start(writingTo url: URL) async throws {
        guard await device.isMicrophoneAllowed() else { throw DomainError.microphoneDenied }
        guard device.hasRoom(url.deletingLastPathComponent()) else { throw DomainError.diskFull }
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
        device.returnMicrophone()
        return elapsed
    }

    // MARK: - Parts

    private func record() throws {
        guard let sound else { throw DomainError.recordingFailed }
        do {
            // A phone call takes the session away, and it doesn't come back by itself.
            try device.takeMicrophone()
            let recorder = try device.makePart(SoundParts.next(after: sound))
            guard recorder.record() else { throw DomainError.recordingFailed }
            self.recorder = recorder
        } catch {
            throw DomainError(error, otherwise: .recordingFailed)
        }
        earlier = elapsed
        missedReadings = 0
        interruptedAt = nil
        growth = GrowthWatch()
        phase = .recording
        followPart()
    }

    private func endPart() {
        keepTime()
        partFollowers.forEach { $0.cancel() }
        partFollowers = []
        recorder?.stop()
        // The next part is named after the size of this one, so the size has to be on disk for good.
        if let recorder { SoundParts.synchronize(recorder.url) }
        recorder = nil
    }

    /// The recorder stopped by itself. What it wrote is kept, and the teller is told how much that is.
    private func breakDown() {
        guard phase == .recording else { return }
        let part = recorder?.url
        endPart()
        // A recorder that could still write put down its last seconds when it was stopped. On a full disk it couldn't,
        // and they are lost.
        let isComplete = part.flatMap(SoundParts.size).map { $0 > growth.size } ?? false
        if !isComplete { elapsed = min(elapsed, earlier + growth.grewAt) }
        phase = .broken
    }

    /// A recorder that stopped by itself says 0, which must not replace the time that was told.
    private func keepTime() {
        elapsed = max(elapsed, earlier + (recorder?.seconds ?? 0))
    }

    // MARK: - Following

    private func followPart() {
        let meter = Task { [weak self, pace = device.pace] in
            while !Task.isCancelled {
                self?.readMeter()
                try? await Task.sleep(for: pace)
            }
        }
        let failures = Task { [weak self, reports = recorder?.failures] in
            guard let reports else { return }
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
        levels = levels.suffix(59) + [min(1, max(0.04, recorder.loudness))]
        if growth.hasStalled(size: SoundParts.size(of: recorder.url) ?? 0, at: elapsed - earlier) { breakDown() }
    }

    private func interrupt() {
        guard phase == .recording else { return }
        pause()
        interruptedAt = .now
    }

    /// Someone who let the phone ring in their pocket goes on telling, so the story has to go on as well.
    private func endInterruption(mayGoOn: Bool) async {
        guard mayGoOn, let interruptedAt, interruptedAt.duration(to: .now) < device.ringing else { return }
        // The other app may need a moment to let go of the microphone.
        for _ in 0..<Self.attempts where self.interruptedAt != nil && phase == .paused {
            do { return try resume() } catch { try? await Task.sleep(for: device.pace * Self.patience) }
        }
    }

    private func followStory() {
        let interruptions = Task { [weak self, notices = device.notices] in
            let changes = notices.notifications(named: AVAudioSession.interruptionNotification)
                .compactMap(Interruption.init)
            for await change in changes {
                switch change {
                case .began: self?.interrupt()
                case .ended(let mayGoOn): await self?.endInterruption(mayGoOn: mayGoOn)
                }
            }
        }
        // The system's audio restarted, and no recorder made before that works any more.
        let resets = Task { [weak self, notices = device.notices] in
            let restarts = notices
                .notifications(named: AVAudioSession.mediaServicesWereResetNotification).map { _ in }
            for await _ in restarts { self?.breakDown() }
        }
        storyFollowers = [interruptions, resets]
    }
}
