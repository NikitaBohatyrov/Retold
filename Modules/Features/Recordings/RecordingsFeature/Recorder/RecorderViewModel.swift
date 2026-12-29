import Domain
import Foundation
import Library
import Observation

@Observable
final class RecorderViewModel {
    struct Language: Identifiable, Hashable {
        let id: String
        let name: String
    }

    private static let languageKey = "recordingLanguage"

    var language: String {
        didSet { UserDefaults.standard.set(language, forKey: Self.languageKey) }
    }
    var isShowingError = false
    private(set) var error = ""
    private(set) var languages: [Language] = []
    let prompt: String

    @ObservationIgnored private let id = ShortID.make("r")
    @ObservationIgnored private let startedAt = Date.now
    @ObservationIgnored private let recorder: any VoiceRecorder
    @ObservationIgnored private let store: RecordingStore
    @ObservationIgnored private let loadLanguages: () async -> [String]
    @ObservationIgnored private let onDone: () -> Void

    init(
        recorder: any VoiceRecorder, store: RecordingStore, loadLanguages: @escaping () async -> [String],
        onDone: @escaping () -> Void
    ) {
        self.recorder = recorder
        self.store = store
        self.loadLanguages = loadLanguages
        self.onDone = onDone
        language = UserDefaults.standard.string(forKey: Self.languageKey) ?? Locale.current.identifier(.bcp47)
        prompt = [
            String(localized: "What did your childhood home smell like?"),
            String(localized: "Who taught you something you still use?"),
            String(localized: "Tell me about a day that changed everything."),
            String(localized: "What do you miss that no longer exists?"),
        ].randomElement() ?? ""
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
        languages = (Set(await loadLanguages()).union([language])).map {
            Language(id: $0, name: Locale.current.localizedString(forIdentifier: $0) ?? $0)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func togglePause() {
        if isPaused { recorder.resume() } else { recorder.pause() }
    }

    /// Closes at once. The store transcribes the story while the teller goes on.
    func finish() async {
        let recording = Recording(id: id, createdAt: startedAt, duration: recorder.stop(), language: language)
        onDone()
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
