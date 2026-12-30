import Domain
import Foundation
import Library
import Observation

@Observable
final class RecorderViewModel {
    /// What came between the teller and the story. Only one that never started has nothing to keep.
    enum Problem: Equatable {
        case cantStart(DomainError)
        case cantGoOn(DomainError)
        /// The recorder stopped by itself, and has what was told until then.
        case brokeDown(kept: Double)
        case cantDelete
    }

    var problem: Problem?
    let prompt: String

    @ObservationIgnored private var recording: Recording
    /// The story was finished or discarded, and its screen is closing.
    @ObservationIgnored private var isOver = false
    @ObservationIgnored private let recorder: any VoiceRecorder
    @ObservationIgnored private let store: RecordingStore
    @ObservationIgnored private let speech: SpeechSetup
    @ObservationIgnored private let onDone: () -> Void

    init(
        recorder: any VoiceRecorder, store: RecordingStore, speech: SpeechSetup, onDone: @escaping () -> Void
    ) {
        self.recorder = recorder
        self.store = store
        self.speech = speech
        self.onDone = onDone
        recording = Recording(duration: 0, language: speech.language)
        recording.stage = .recording
        prompt = [
            String(localized: "What did your childhood home smell like?"),
            String(localized: "Who taught you something you still use?"),
            String(localized: "Tell me about a day that changed everything."),
            String(localized: "What do you miss that no longer exists?"),
        ].randomElement() ?? ""
    }

    var languages: [SpeechSetup.Language] { speech.languages }
    var language: String {
        get { speech.language }
        set {
            speech.language = newValue
            Task { await keepLanguage() }
        }
    }

    var levels: [Double] { recorder.levels }
    var elapsed: Double { recorder.elapsed }
    var isActive: Bool { recorder.phase != .idle }
    var isPaused: Bool { recorder.phase == .paused }
    var isBroken: Bool { recorder.phase == .broken }

    func start() async {
        do {
            let sound = try await store.begin(recording)
            try await recorder.start(writingTo: sound)
        } catch {
            problem = .cantStart(DomainError(error, otherwise: .recordingFailed))
        }
        // Discarded while iOS was still asking for the microphone.
        guard !isOver else { return _ = recorder.stop() }
        await speech.loadLanguages()
        await keepLanguage()
    }

    func togglePause() {
        guard isPaused else { return recorder.pause() }
        do {
            try recorder.resume()
        } catch {
            problem = .cantGoOn(DomainError(error, otherwise: .recordingFailed))
        }
    }

    func recorderBrokeDown() {
        problem = .brokeDown(kept: recorder.elapsed.rounded(.down))
    }

    /// Closes at once. The store keeps the story and has it written down while the teller goes on.
    func finish() async {
        guard !isOver else { return }
        isOver = true
        recording.duration = recorder.stop()
        recording.language = language
        onDone()
        // Starts the download, if there is one, even when other recordings are written down first. Older ones may
        // have been waiting for the same model.
        Task { [speech, store] in
            await speech.prepare()
            if speech.phase == .ready { store.goOn() }
        }
        await store.finish(recording)
    }

    func discard() async {
        isOver = true
        _ = recorder.stop()
        do {
            try await store.discard(recording.id)
            onDone()
        } catch {
            // Left alone, the story would come back as one that was cut short.
            problem = .cantDelete
        }
    }

    func close() { onDone() }

    /// A story that is cut short is written down in the language it was told in, so that is saved while it is told.
    private func keepLanguage() async {
        guard !isOver, recording.language != language else { return }
        recording.language = language
        await store.update(recording)
    }
}
