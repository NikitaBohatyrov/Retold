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
    /// What the AI did not get to, while there is a draft worth keeping without it.
    private(set) var unfinished: WriteBookUseCase.Unfinished?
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

    /// The draft as it is being written.
    private var draft: Book?
    /// The draft the last run left, which the next one goes on from.
    @ObservationIgnored private var reached: Book?
    @ObservationIgnored private var work: Task<WriteBookUseCase.Draft, any Error>?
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

    /// Why the draft is not all of it, what is missing, and what the reader can do.
    var unfinishedNote: String? {
        guard let unfinished else { return nil }
        let reason = unfinished.reason.explanation
        if case .retell = job {
            return String(localized: """
            \(reason) The rest of the chapter still has its old telling. Continue with it, or keep these pages and \
            retell the chapter another time.
            """)
        }
        let titles = unfinished.recordings.compactMap { recordings[$0]?.displayTitle }.map { "“\($0)”" }
        return String(localized: """
        \(reason) Still to write: \(titles.formatted(.list(type: .and))). Continue with that, or keep these pages and \
        add the rest later from the book's menu.
        """)
    }

    /// Whether another account, or credit in this one, is what the rest waits for.
    var needsAccount: Bool { unfinished.map { Self.needsAccount($0.reason) } ?? false }

    func run() async {
        guard state != .review, let book = books[job.bookID] else { return }
        // The task is a value of its own so that Stop can end the writing and leave the screen with what there is.
        let work = Task { try await write(from: reached ?? book) }
        self.work = work
        do {
            let result = try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
            show(result.book, unfinished: result.unfinished, since: book)
        } catch {
            if Task.isCancelled { return }
            if let reached, var rest = unfinished {
                rest.reason = error is CancellationError ? .stopped : error as? WritingError ?? rest.reason
                show(reached, unfinished: rest, since: book)
            } else if error is CancellationError {
                onDone(nil)
            } else {
                draft = nil
                state = .failed(error.explanation, needsAccount: Self.needsAccount(error))
            }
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

    /// Ends the writing. What is written by then is there to keep, and with nothing written the screen closes.
    func stop() { work?.cancel() }

    /// Runs the job again, or the rest of it when a part is done.
    func retry() {
        isConnecting = false
        showsBefore = false
        state = .writing("")
        attempt += 1
    }

    private func show(_ book: Book, unfinished: WriteBookUseCase.Unfinished?, since old: Book) {
        draft = book
        reached = book
        self.unfinished = unfinished
        changes = book.changes(since: old)
        if let first = changes.lazy.compactMap(\.passageID).first { bookmark.turn(to: first) }
        state = changes.isEmpty && unfinished == nil ? .unchanged : .review
    }

    private func write(from book: Book) async throws -> WriteBookUseCase.Draft {
        switch job {
        case .add(let ids, _):
            let stories = (unfinished?.recordings ?? ids).compactMap { recordings[$0] }
            return try await write.add(stories, to: book) { recording in
                state = .writing(String(localized: "Working in “\(recording.displayTitle)”"))
            } onDraft: { [weak self] in
                self?.follow($0, from: book)
            }
        case .retell(let act, _, let tone):
            let title = book.acts.first { $0.id == act }?.title ?? ""
            state = .writing(String(localized: "Retelling “\(title)”"))
            return try await write.retell(
                act, of: book, in: tone, passages: unfinished?.passages, recordings: recordings.recordings
            ) { [weak self] in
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

    private static func needsAccount(_ error: any Error) -> Bool {
        [WritingError.notConnected, .outOfCredit].contains(error as? WritingError)
    }
}
