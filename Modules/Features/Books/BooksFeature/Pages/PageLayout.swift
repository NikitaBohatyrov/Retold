import Domain
import Observation
import Publishing

/// A book laid out for the space it has, and the page that is open.
@Observable
final class PageLayout {
    private(set) var pages: [BookPage] = []
    private(set) var style: PageStyle?
    private(set) var isSpread = false
    /// Counts the layouts. A page controller cannot change its spine or its pages, so each layout opens a new one.
    private(set) var version = 0
    /// The page in view, or the left one of a spread.
    var current = 0

    /// Lays the book out again and opens it at `place`, or at its first chapter.
    func update(_ book: Book, style: PageStyle, isSpread: Bool, place: Passage.ID?) async {
        let laidOut = await Paginator(style: style).pages(of: book, asSpread: isSpread)
        guard !Task.isCancelled else { return }
        pages = laidOut
        self.style = style
        self.isSpread = isSpread
        current = page(of: place) ?? opening
        version += 1
    }

    /// The passages in view, in reading order.
    var visible: [Passage.ID] {
        pages.indices.contains(current) ? pages[current...].prefix(isSpread ? 2 : 1).flatMap(\.passageIDs) : []
    }

    func open(_ place: Passage.ID?) {
        guard let place, !visible.contains(place), let page = page(of: place) else { return }
        current = page
    }

    /// The first page of text, or the title page of an empty book.
    private var opening: Int {
        left(of: pages.firstIndex { $0.number == 1 } ?? pages.firstIndex { $0.content == .title } ?? 0)
    }

    private func page(of place: Passage.ID?) -> Int? {
        guard let place else { return nil }
        return pages.firstIndex { $0.passageIDs.contains(place) }.map(left)
    }

    private func left(of index: Int) -> Int {
        isSpread ? index - index % 2 : index
    }
}
