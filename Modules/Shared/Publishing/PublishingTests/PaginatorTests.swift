import CoreGraphics
import Domain
import PreviewSupport
import Testing
@testable import Publishing

struct PaginatorTests {
    @Test func everyWordLandsOnAPageOnceAndInOrder() {
        var book = Book.fixture
        book.acts[0].passages[0].text = (0..<2_000).map { "word\($0)" }.joined(separator: " ")

        let pages = Paginator(style: .print).layOut(book)

        let printed = pages.flatMap(Self.blocks).map(\.text).joined(separator: " ").split(whereSeparator: \.isWhitespace)
            .joined()
        let written = book.passages.map(\.text).joined(separator: " ").split(whereSeparator: \.isWhitespace)
            .joined()
        #expect(printed == written)
        #expect(pages.count > 6)
    }

    @Test func aChapterOpensOnANewPageWithItsTitle() {
        let pages = Paginator(style: .print).layOut(.fixture)

        #expect(pages.map(\.content).prefix(2) == [.cover, .title])
        #expect(pages.compactMap(Self.chapter) == ["The workshop", "The sea"])
        #expect(pages.compactMap(\.number) == [1, 2])
    }

    @Test func aSpreadHasTheCoverOnTheRightAndAnEvenCount() {
        let pages = Paginator(style: .print).layOut(.fixture, asSpread: true)

        #expect(pages[0].content == .outside)
        #expect(pages[1].content == .cover)
        #expect(pages[3].content == .title)
        #expect(pages.count.isMultiple(of: 2))
    }

    @Test func aChapterWithoutPassagesIsLeftOut() {
        var book = Book.fixture
        book.acts.append(Act(title: "Later"))

        #expect(Paginator(style: .print).layOut(book).compactMap(Self.chapter).count == 2)
    }

    @Test func aLongPassageFillsThePageToItsLastLine() throws {
        var book = Book.fixture
        book.acts[0].passages[0].text = Array(repeating: "a long evening by the harbour", count: 400).joined(separator: " ")

        let pages = Paginator(style: .print).layOut(book)

        let full = try #require(pages.first { Self.chapter($0) == nil && !Self.blocks($0).isEmpty })
        let used = CGFloat(Self.blocks(full).reduce(0) { $0 + $1.lines.count }) * PageStyle.print.lineHeight
        #expect(PageStyle.print.textHeight - used < PageStyle.print.lineHeight)
    }

    @Test(arguments: 60..<90) func noLastLineStandsAloneOnAPage(words: Int) {
        var book = Book.fixture
        book.acts = [Act(id: "a", title: "One", passages: [
            Passage(id: "p", text: Array(repeating: "harbour", count: words * 4).joined(separator: " ")),
        ])]

        let pages = Paginator(style: .print).layOut(book)

        #expect(Self.blocks(pages[pages.count - 1]).allSatisfy { $0.lines.count > 1 })
    }

    private static func blocks(_ page: BookPage) -> [BookPage.Block] {
        if case .text(_, let blocks) = page.content { blocks } else { [] }
    }

    private static func chapter(_ page: BookPage) -> String? {
        if case .text(let chapter, _) = page.content { chapter } else { nil }
    }
}
