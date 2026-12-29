import Domain
import Library
import Observation
import Publishing
import UIKit

@Observable
final class BookViewModel {
    struct Outputs {
        var onRead: () -> Void
        var onEditDetails: () -> Void
        var onWrite: (WritingJob) -> Void
        var onDeleted: () -> Void
    }

    /// The exported file on show.
    var preview: URL?
    var isShowingError = false
    private(set) var error = ""
    private(set) var isExporting = false

    @ObservationIgnored private let id: Book.ID
    @ObservationIgnored private let books: BookStore
    @ObservationIgnored private let recordings: RecordingStore
    @ObservationIgnored private let outputs: Outputs

    init(id: Book.ID, books: BookStore, recordings: RecordingStore, outputs: Outputs) {
        self.id = id
        self.books = books
        self.recordings = recordings
        self.outputs = outputs
    }

    var book: Book? { books[id] }
    var photo: UIImage? { books.photos[id].flatMap(UIImage.init(data:)) }

    /// Recordings with words that this book has not used yet.
    var unusedRecordings: [Recording] {
        let used = Set(book?.recordingIDs ?? [])
        return recordings.recordings.filter { !used.contains($0.id) && !$0.transcript.isEmpty }
    }

    func read() { outputs.onRead() }
    func editDetails() { outputs.onEditDetails() }
    func add(_ recording: Recording.ID) { outputs.onWrite(.add([recording], to: id)) }
    func retell(_ act: Act.ID, in tone: Tone) { outputs.onWrite(.retell(act, of: id, in: tone)) }

    func exportPDF() async {
        await export { try await PrintExporter().export($0, photo: self.photo) }
    }

    func exportWeb() async {
        await export { try WebExporter().export($0, photo: self.books.photos[$0.id]) }
    }

    func delete() async {
        do {
            try await books.delete(id)
            outputs.onDeleted()
        } catch {
            show(error)
        }
    }

    private func export(_ make: (Book) async throws -> URL) async {
        guard let book else { return }
        isExporting = true
        defer { isExporting = false }
        do {
            preview = try await make(book)
        } catch {
            show(error)
        }
    }

    private func show(_ error: any Error) {
        self.error = error.explanation
        isShowingError = true
    }
}
