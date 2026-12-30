import Domain

/// One page of a laid out book.
public nonisolated struct BookPage: Identifiable, Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case cover, title, blank
        /// The table beside a closed book.
        case outside
        case text(chapter: String?, blocks: [Block])
    }

    /// The lines of a passage that are on this page.
    public struct Block: Identifiable, Equatable, Sendable {
        public let passageID: Passage.ID
        public let text: String
        /// Where in the passage its first line on this page starts.
        public let character: Int
        let passage: PassageText
        let lines: Range<Int>

        public var id: Passage.ID { passageID }
    }

    /// Its place in the book, from 0.
    public let id: Int
    public let content: Content
    /// The printed number, on pages of text only.
    public let number: Int?

    /// The text at the top of the page, if it has any.
    public var start: Block? { blocks.first }

    /// Whether the page has a line of the passage that starts at `character` or before it.
    public func holds(_ passage: Passage.ID, before character: Int) -> Bool {
        blocks.contains { $0.passageID == passage && $0.character <= character }
    }

    private var blocks: [Block] {
        if case .text(_, let blocks) = content { blocks } else { [] }
    }
}
