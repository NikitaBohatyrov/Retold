import DesignSystem
import Domain
import Foundation
import Library
import Observation

@Observable
final class RecordingsViewModel {
    struct Outputs {
        var onRecord: () -> Void
        var onOpen: (Recording.ID) -> Void
        var onMakeBook: ([Recording.ID]) -> Void
        var onAddToBook: ([Recording.ID], Book.ID) -> Void
        /// The bottom of the screen belongs to the selection while there is one.
        var onSelecting: (Bool) -> Void
    }

    var query = ""
    var selection: Set<Recording.ID> = []
    var isSelecting = false {
        didSet {
            selection = []
            outputs.onSelecting(isSelecting)
        }
    }
    var isConfirmingDelete = false
    var isShowingError = false
    private(set) var error = ""
    private var toDelete: Set<Recording.ID> = []

    @ObservationIgnored private let store: RecordingStore
    @ObservationIgnored private let bookStore: BookStore
    @ObservationIgnored private let speech: SpeechSetup
    @ObservationIgnored private let outputs: Outputs

    init(store: RecordingStore, books: BookStore, speech: SpeechSetup, outputs: Outputs) {
        self.store = store
        bookStore = books
        self.speech = speech
        self.outputs = outputs
    }

    var isLoaded: Bool { store.isLoaded }
    var isEmpty: Bool { store.isLoaded && store.recordings.isEmpty }
    var books: [Book] { bookStore.books }

    var rows: [RecordingRow.Model] {
        store.recordings.filter(matches).map { recording in
            RecordingRow.Model(
                id: recording.id, title: recording.displayTitle, summary: recording.digest?.summary ?? "",
                day: recording.createdAt.formatted(.relative(presentation: .named)),
                length: recording.duration.clock, spokenLength: recording.duration.spokenDuration,
                bookCount: bookStore.books(using: recording.id).count,
                work: store.working.contains(recording.id) ? work(on: recording) : nil,
                failure: store.failures[recording.id]?.explanation
            )
        }
    }

    /// Only a transcribed recording has words a book can use.
    var canUseSelection: Bool {
        !selection.isEmpty && selection.allSatisfy { store[$0]?.transcript.isEmpty == false }
    }

    var deleteWarning: String {
        let used = Set(toDelete.flatMap { bookStore.books(using: $0).map(\.title) })
        return used.isEmpty
            ? String(localized: "The sound and its text will be gone for good.")
            : String(localized: """
            \(used.sorted().formatted()) will keep the text, but you won't be able to hear it or change its tone. \
            The sound will be gone for good.
            """)
    }

    func load() async {
        await attempt {
            try await bookStore.load()
            try await store.load()
        }
    }

    func record() { outputs.onRecord() }
    func open(_ id: Recording.ID) { outputs.onOpen(id) }
    func retry(_ id: Recording.ID) async { await store.work(on: id) }

    func makeBook() {
        outputs.onMakeBook(orderedSelection)
        isSelecting = false
    }

    func add(to book: Book.ID) {
        outputs.onAddToBook(orderedSelection, book)
        isSelecting = false
    }

    func askToDelete(_ ids: Set<Recording.ID>) {
        toDelete = ids
        isConfirmingDelete = true
    }

    func delete() async {
        await attempt { try await store.delete(toDelete) }
        selection.subtract(toDelete)
    }

    private func work(on recording: Recording) -> String {
        if recording.stage == .recorded, recording.language == speech.language, case .preparing(let share) = speech.phase {
            return String(localized: "Downloading the speech model, \(share.formatted(.percent.precision(.fractionLength(0))))")
        }
        return String(localized: "Listening to it…")
    }

    /// Oldest first, the order the stories were told in.
    private var orderedSelection: [Recording.ID] {
        store.recordings.reversed().map(\.id).filter(selection.contains)
    }

    private func matches(_ recording: Recording) -> Bool {
        guard !query.isEmpty else { return true }
        return recording.displayTitle.localizedStandardContains(query)
            || recording.digest?.summary.localizedStandardContains(query) == true
            || recording.transcript.contains { $0.text.localizedStandardContains(query) }
    }

    private func attempt(_ work: () async throws -> Void) async {
        do {
            try await work()
        } catch {
            self.error = error.explanation
            isShowingError = true
        }
    }
}
