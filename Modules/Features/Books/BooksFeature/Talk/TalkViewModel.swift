import Domain
import Library
import Observation
import UIKit

/// The chat about one book. What the AI does in it stays a draft until the reader keeps it.
@Observable
final class TalkViewModel {
    let talk: BookTalk
    let setup: ChatSetup
    /// The pages of the draft, over the chat.
    var isReviewing = false
    /// Shows the book as it was, to compare.
    var showsBefore = false
    var isShowingRules = false
    var isAskingToClose = false
    var isShowingSaveError = false
    private(set) var saveError = ""
    private(set) var isSaving = false
    /// Opens the review at the first change.
    private(set) var bookmark = Bookmark()

    @ObservationIgnored private let books: BookStore
    /// Gets the first passage that was kept, or nil when nothing was.
    @ObservationIgnored private let onDone: (Passage.ID?) -> Void
    @ObservationIgnored private var kept: Passage.ID?

    init(
        book: Book, books: BookStore, recordings: RecordingStore, write: WriteBookUseCase,
        onDone: @escaping (Passage.ID?) -> Void
    ) {
        talk = BookTalk(book: book, recordings: recordings.recordings, write: write)
        setup = .talk(about: book, with: talk)
        self.books = books
        self.onDone = onDone
    }

    var photo: UIImage? { books.photos[talk.book.id].flatMap(UIImage.init(data:)) }

    /// The book on show in the review.
    var book: Book { showsBefore ? talk.book : talk.draft }

    var marks: Set<Passage.ID> {
        Set(talk.changes.compactMap { showsBefore ? $0.formerPassageID : $0.passageID })
    }

    var canCompare: Bool { talk.changes.contains { $0.formerPassageID != nil } }

    func review() {
        showsBefore = false
        bookmark = Bookmark()
        if let first = talk.changes.lazy.compactMap(\.passageID).first { bookmark.turn(to: first) }
        isReviewing = true
    }

    func keep() async {
        guard !isSaving else { return }
        let draft = talk.draft
        let first = talk.changes.lazy.compactMap(\.passageID).first
        await save(draft) {
            self.talk.keep(draft)
            self.kept = first ?? self.kept
            self.isReviewing = false
        }
    }

    func keepAndClose() async {
        await keep()
        if isShowingSaveError { return }
        // The AI may have gone on while the book was being saved.
        if talk.hasChanges { isAskingToClose = true } else { onDone(kept) }
    }

    func discard() {
        talk.discard()
        isReviewing = false
    }

    /// The rule ends at once, in the book as it is saved. What else the draft holds is still there to look at.
    func remove(_ rule: String) async {
        guard !isSaving else { return }
        var book = talk.book
        book.rules.removeAll { $0 == rule }
        guard book != talk.book else { return talk.removeRule(rule) }
        await save(book) { self.talk.removeRule(rule) }
    }

    func close() {
        if talk.hasChanges { isAskingToClose = true } else { onDone(kept) }
    }

    func discardAndClose() {
        talk.discard()
        onDone(kept)
    }

    private func save(_ book: Book, then finish: () -> Void) async {
        guard books[book.id] == talk.book else {
            saveError = String(localized: """
            This book was changed in another window. To go on with that version, discard the changes here and open \
            the chat again.
            """)
            isShowingSaveError = true
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await books.save(book)
            finish()
        } catch {
            saveError = String(
                localized: "\(error.explanation) The changes are still here, so you can keep them again."
            )
            isShowingSaveError = true
        }
    }
}
