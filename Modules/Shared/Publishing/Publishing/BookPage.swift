import Domain

/// One page of a laid out book.
public nonisolated struct BookPage: Identifiable, Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case cover, title, blank
        case text(chapter: String?, blocks: [Block])
    }

    /// The part of a passage that is on this page.
    public struct Block: Identifiable, Equatable, Sendable {
        public let passageID: Passage.ID
        public let text: String

        public var id: Passage.ID { passageID }
    }

    /// Its place in the book, from 0.
    public let id: Int
    public let content: Content
    /// The printed number, on pages of text only.
    public let number: Int?

    public var passageIDs: [Passage.ID] {
        if case .text(_, let blocks) = content { blocks.map(\.passageID) } else { [] }
    }
}
