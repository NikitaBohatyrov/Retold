import Domain
import Library
import Observation
import UIKit

@Observable
final class BookDetailsViewModel {
    private static let authorKey = "lastAuthor"

    var title: String
    var author: String
    var tone: Tone
    var cover: CoverStyle
    var isShowingError = false
    private(set) var error = ""
    private(set) var photo: UIImage?
    let isNew: Bool

    @ObservationIgnored private var photoData: Data?
    /// A photo that is kept but couldn't be read looks like none, and must not be deleted for it.
    @ObservationIgnored private var hasNewPhoto = false
    @ObservationIgnored private var book: Book
    @ObservationIgnored private let recordingCount: Int
    @ObservationIgnored private let books: BookStore
    @ObservationIgnored private let onCancel: () -> Void
    @ObservationIgnored private let onSaved: (Book.ID) -> Void

    init(
        id: Book.ID?, recordingCount: Int, books: BookStore, onCancel: @escaping () -> Void,
        onSaved: @escaping (Book.ID) -> Void
    ) {
        let kept = id.flatMap { books[$0] }
        let author = UserDefaults.standard.string(forKey: Self.authorKey) ?? ""
        let book = kept ?? Book(title: "", author: author)
        self.book = book
        self.books = books
        self.recordingCount = recordingCount
        self.onCancel = onCancel
        self.onSaved = onSaved
        isNew = kept == nil
        title = book.title
        self.author = book.author
        tone = book.tone
        cover = book.cover
        photoData = books.photos[book.id]
        photo = photoData.flatMap(UIImage.init(data:))
    }

    var canSave: Bool { !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var saveTitle: String {
        guard isNew else { return String(localized: "Save") }
        return recordingCount > 0 ? String(localized: "Write it") : String(localized: "Create")
    }

    /// Says what a tone does and, before anything is written, what leaves the phone.
    var toneNote: String {
        let note = isNew
            ? String(localized: "You can retell any chapter in another tone later.")
            : String(localized: "New stories are told in this tone. Retell a chapter to change what is written.")
        guard recordingCount > 0 else { return note }
        let sent = String(localized: """
        To write, Retold sends the words of the recordings to AI Connect by TensorPass. The sound stays on this phone.
        """)
        return note + "\n\n" + sent
    }

    func cancel() { onCancel() }

    func setPhoto(_ load: () async throws -> Data?) async {
        do {
            guard let data = try await load() else { return }
            guard let small = await CoverPhoto.prepared(data) else { throw CocoaError(.fileReadCorruptFile) }
            photoData = small
            hasNewPhoto = true
            photo = UIImage(data: small)
        } catch {
            show(error)
        }
    }

    func removePhoto() {
        photoData = nil
        hasNewPhoto = true
        photo = nil
    }

    func save() async {
        book.title = title.trimmingCharacters(in: .whitespaces)
        book.author = author.trimmingCharacters(in: .whitespaces)
        book.tone = tone
        book.cover = cover
        do {
            try await books.save(book)
            if hasNewPhoto { try await books.setPhoto(photoData, of: book.id) }
            UserDefaults.standard.set(book.author, forKey: Self.authorKey)
            onSaved(book.id)
        } catch {
            show(error)
        }
    }

    private func show(_ error: any Error) {
        self.error = error.explanation
        isShowingError = true
    }
}
