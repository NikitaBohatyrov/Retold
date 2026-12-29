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
    private(set) var current = 0

    /// Lays the book out again and opens it at `place`, or at its first chapter. The place is read once the pages are
    /// ready, because the reader may turn a page of the old ones meanwhile.
    func update(_ book: Book, style: PageStyle, isSpread: Bool, place: () -> BookPlace?) async {
        let laidOut = await Paginator(style: style).pages(of: book, asSpread: isSpread)
        guard !Task.isCancelled else { return }
        pages = laidOut
        self.style = style
        self.isSpread = isSpread
        current = page(of: place()) ?? opening
        version += 1
    }

    /// The line the page in view starts with, if it has text.
    var place: BookPlace? {
        visible.lazy.compactMap(\.start).first.map { BookPlace(passage: $0.passageID, character: $0.character) }
    }

    /// The numbers printed on the pages in view.
    var numbers: [Int] { visible.compactMap(\.number) }

    var step: Int { isSpread ? 2 : 1 }

    func open(_ place: BookPlace?) {
        if let page = page(of: place) { current = page }
    }

    func turn(by steps: Int) {
        let page = current + steps * step
        if pages.indices.contains(page) { current = page }
    }

    /// The reader turned a page. False when it was a page of an earlier layout, whose numbers mean nothing here.
    func turned(to page: Int, in version: Int) -> Bool {
        guard version == self.version, pages.indices.contains(page) else { return false }
        current = left(of: page)
        return true
    }

    private var visible: ArraySlice<BookPage> {
        pages.indices.contains(current) ? pages[current...].prefix(step) : []
    }

    /// The first page of text, or the title page of an empty book.
    private var opening: Int {
        left(of: pages.firstIndex { $0.number == 1 } ?? pages.firstIndex { $0.content == .title } ?? 0)
    }

    private func page(of place: BookPlace?) -> Int? {
        guard let place else { return nil }
        return pages.lastIndex { $0.holds(place.passage, before: place.character) }.map(left)
    }

    private func left(of index: Int) -> Int {
        isSpread ? index - index % 2 : index
    }
}
