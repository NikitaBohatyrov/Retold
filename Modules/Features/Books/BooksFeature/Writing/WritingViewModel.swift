import Domain
import Library
import Observation

/// Runs one writing job on a draft. The book changes only when the reader keeps the draft.
@Observable
final class WritingViewModel {
    enum State: Equatable {
        case writing(String)
        case review([BookChange])
        /// The AI found nothing to add or change.
        case unchanged
        case failed(String, needsAccount: Bool)
    }

    private(set) var state = State.writing("")
    var isConnecting = false
    /// Changes when the job should run again, which restarts the view's task.
    private(set) var attempt = 0

    @ObservationIgnored private var draft: Book?
    @ObservationIgnored private let job: WritingJob
    @ObservationIgnored private let books: BookStore
    @ObservationIgnored private let recordings: RecordingStore
    @ObservationIgnored private let write: WriteBookUseCase
    @ObservationIgnored private let onDone: () -> Void

    init(
        job: WritingJob, books: BookStore, recordings: RecordingStore, write: WriteBookUseCase,
        onDone: @escaping () -> Void
    ) {
        self.job = job
        self.books = books
        self.recordings = recordings
        self.write = write
        self.onDone = onDone
    }

    func run() async {
        guard draft == nil, let book = books[job.bookID] else { return }
        do {
            let result = try await result(for: book)
            draft = result.book
            state = result.changes.isEmpty ? .unchanged : .review(result.changes)
        } catch is CancellationError {
            return
        } catch {
            let needsAccount = [WritingError.notConnected, .outOfCredit].contains(error as? WritingError)
            state = .failed(error.explanation, needsAccount: needsAccount)
        }
    }

    func keep() async {
        guard let draft else { return }
        do {
            try await books.save(draft)
            onDone()
        } catch {
            state = .failed(error.explanation, needsAccount: false)
        }
    }

    func close() { onDone() }
    func connect() { isConnecting = true }

    func retry() {
        isConnecting = false
        attempt += 1
    }

    private func result(for book: Book) async throws -> WriteBookUseCase.Draft {
        switch job {
        case .add(let ids, _):
            let chosen = ids.compactMap { recordings[$0] }
            return try await write.add(chosen, to: book) { recording in
                state = .writing(String(localized: "Working in “\(recording.displayTitle)”"))
            }
        case .retell(let act, _, let tone):
            let title = book.acts.first { $0.id == act }?.title ?? ""
            state = .writing(String(localized: "Retelling “\(title)”"))
            return try await write.retell(act, of: book, in: tone, recordings: recordings.recordings)
        }
    }
}
