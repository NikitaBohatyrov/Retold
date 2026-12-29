import Domain
import Foundation
import Library
import Observation

@Observable
final class RecorderViewModel {
    var isShowingError = false
    private(set) var error = ""
    let prompt: String

    @ObservationIgnored private let id = ShortID.make("r")
    @ObservationIgnored private let startedAt = Date.now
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
        set { speech.language = newValue }
    }

    var levels: [Double] { recorder.levels }
    var elapsed: Double { recorder.elapsed }
    var isActive: Bool { recorder.phase != .idle }
    var isPaused: Bool { recorder.phase == .paused }

    func start() async {
        do {
            try await recorder.start(writingTo: try await store.audioURL(for: id))
        } catch {
            self.error = error.explanation
            isShowingError = true
        }
        await speech.loadLanguages()
    }

    func togglePause() {
        if isPaused { recorder.resume() } else { recorder.pause() }
    }

    /// Closes at once. The store transcribes the story while the teller goes on.
    func finish() async {
        let recording = Recording(id: id, createdAt: startedAt, duration: recorder.stop(), language: language)
        onDone()
        // Shows the download, if there is one. The transcriber waits for the same model.
        Task { [speech] in await speech.prepare() }
        do {
            try await store.add(recording)
        } catch {
            self.error = error.explanation
            isShowingError = true
        }
    }

    func discard() async {
        _ = recorder.stop()
        await store.discard(id)
        onDone()
    }
}
