import Foundation

extension WriteBookUseCase {
    /// The book as the AI would have it, for the reader to keep or not.
    public struct Draft: Sendable {
        public let book: Book
        public let changes: [BookChange]
        /// What is left when the work stopped early. Everything in `book` holds all the same.
        public let unfinished: Unfinished?

        init(_ book: Book, from old: Book, unfinished: Unfinished? = nil) {
            self.book = book
            changes = book.changes(since: old)
            self.unfinished = unfinished
        }
    }

    /// Why the work stopped and what it did not get to. Calling the use case again with the draft and the rest goes on
    /// from there, so nothing that was finished is paid for twice.
    public struct Unfinished: Equatable, Sendable {
        public var reason: WritingError
        /// The recordings that are not worked in, or only in part.
        public var recordings: [Recording.ID] = []
        /// The passages that still have their old telling.
        public var passages: Set<Passage.ID> = []
    }
}
