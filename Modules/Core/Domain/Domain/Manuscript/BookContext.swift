import Foundation

/// What the AI reads of a book: a short outline of all of it, and in full only the passages it works on, each with
/// the one before and the one after.
public struct BookContext {
    public let book: Book

    public init(book: Book) {
        self.book = book
    }

    /// One line per passage: its id, when it happened and how it opens.
    public var outline: String {
        guard !book.isEmpty || !book.acts.isEmpty else { return "The book is empty." }
        return book.acts.map { act in
            let lines = act.passages.map { passage in
                let when = passage.when.map { " (\($0))" } ?? ""
                return "  \(passage.id)\(when): \(Self.opening(passage.text))"
            }
            return (["\(act.id) \"\(act.title)\""] + lines).joined(separator: "\n")
        }.joined(separator: "\n")
    }

    /// The named passages in book order, with their neighbours marked as context. Neighbours cross act borders,
    /// since a chapter's opening has to follow the end of the last one.
    public func excerpt(of ids: Set<Passage.ID>) -> String {
        let all = book.passages
        let chosen = all.indices.filter { ids.contains(all[$0].id) }
        let shown = Set(chosen.flatMap { [$0 - 1, $0, $0 + 1] }).filter(all.indices.contains).sorted()
        return shown.map { index in
            let label = ids.contains(all[index].id) ? "" : "[context only, do not edit]\n"
            return label + ManuscriptCodec.markdown(all[index])
        }.joined(separator: "\n\n")
    }

    public static func opening(_ text: String, words: Int = 14) -> String {
        let all = text.split(whereSeparator: \.isWhitespace)
        return all.prefix(words).joined(separator: " ") + (all.count > words ? "…" : "")
    }
}
