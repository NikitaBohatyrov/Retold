import Domain
import Library
import Observation
import UIKit

/// Runs one writing job on a draft. The book changes only when the reader keeps the draft.
@Observable
final class WritingViewModel {
    enum State: Equatable {
        case writing(String)
        case review
        /// The AI found nothing to add or change.
        case unchanged
        case failed(String, needsAccount: Bool)
    }

    private(set) var state = State.writing("")
    private(set) var changes: [BookChange] = []
    let bookmark = Bookmark()
    /// Shows the book as it was, to compare.
    var showsBefore = false
    var isConnecting = false
    var isShowingSaveError = false
    private(set) var saveError = ""
    /// Stays true once the draft is saved, because the screen is closing then.
    private(set) var isSaving = false
    /// Changes when the job should run again, which restarts the view's task.
    private(set) var attempt = 0

    private var draft: Book?
    @ObservationIgnored private let job: WritingJob
    @ObservationIgnored private let books: BookStore
    @ObservationIgnored private let recordings: RecordingStore
    @ObservationIgnored private let write: WriteBookUseCase
    /// Gets the first passage that was kept, or nil when nothing was.
    @ObservationIgnored private let onDone: (Passage.ID?) -> Void

    init(
        job: WritingJob, books: BookStore, recordings: RecordingStore, write: WriteBookUseCase,
        onDone: @escaping (Passage.ID?) -> Void
    ) {
        self.job = job
        self.books = books
        self.recordings = recordings
        self.write = write
        self.onDone = onDone
    }

    var photo: UIImage? { books.photos[job.bookID].flatMap(UIImage.init(data:)) }

    /// The book on show: the draft as it grows, or the book as it was.
    var book: Book? { showsBefore ? books[job.bookID] : draft ?? books[job.bookID] }

    var marks: Set<Passage.ID> { showsBefore ? [] : Set(changes.compactMap(\.passageID)) }

    /// Only an edit has a before to compare with. A new passage is simply not there.
    var canCompare: Bool {
        changes.contains { if case .edited = $0 { true } else { false } }
    }

    func run() async {
        guard state != .review, let book = books[job.bookID] else { return }
        do {
            let result = try await result(for: book)
            draft = result.book
            changes = result.changes
            if let first = changes.lazy.compactMap(\.passageID).first { bookmark.turn(to: first) }
            state = changes.isEmpty ? .unchanged : .review
        } catch is CancellationError {
            return
        } catch {
            draft = nil
            let needsAccount = [WritingError.notConnected, .outOfCredit].contains(error as? WritingError)
            state = .failed(error.explanation, needsAccount: needsAccount)
        }
    }

    func keep() async {
        guard let draft, !isSaving else { return }
        isSaving = true
        do {
            try await books.save(draft)
            onDone(changes.lazy.compactMap(\.passageID).first)
        } catch {
            // The draft stays. Writing it again would cost the reader's AI account a second time.
            isSaving = false
            saveError = error.explanation
            isShowingSaveError = true
        }
    }

    func close() { onDone(nil) }
    func connect() { isConnecting = true }

    func retry() {
        isConnecting = false
        attempt += 1
    }

    private func result(for book: Book) async throws -> WriteBookUseCase.Draft {
        switch job {
        case .add(let ids, _):
            return try await write.add(ids.compactMap { recordings[$0] }, to: book) { recording in
                state = .writing(String(localized: "Working in “\(recording.displayTitle)”"))
            } onDraft: { [weak self] in
                self?.follow($0, from: book)
            }
        case .retell(let act, _, let tone):
            let title = book.acts.first { $0.id == act }?.title ?? ""
            state = .writing(String(localized: "Retelling “\(title)”"))
            return try await write.retell(act, of: book, in: tone, recordings: recordings.recordings) { [weak self] in
                self?.follow($0, from: book)
            }
        }
    }

    /// Turns to the passage that was just written.
    private func follow(_ draft: Book, from book: Book) {
        let known = Dictionary((self.draft ?? book).passages.map { ($0.id, $0) }) { first, _ in first }
        self.draft = draft
        if let latest = draft.passages.last(where: { known[$0.id] != $0 }) { bookmark.turn(to: latest.id) }
    }
}
