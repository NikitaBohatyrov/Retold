import Domain
import PreviewSupport
import Publishing
import SwiftUI
import Testing
@testable import BooksFeature

struct PageLayoutTests {
    private let layout = PageLayout()

    @Test func unfoldingThePhoneKeepsThePlace() async {
        await lay(SampleStories.book, at: BookPlace(passage: "p-loaf"))
        #expect(shows("p-loaf"))

        await lay(SampleStories.book, style: .print, isSpread: true, at: BookPlace(passage: "p-loaf"))

        #expect(shows("p-loaf"))
        #expect(layout.current.isMultiple(of: 2))
    }

    @Test func turningThePhoneAndBackKeepsThePlaceInsideALongPassage() async throws {
        let bookmark = Bookmark()
        await lay(.long, at: nil)
        #expect(layout.turned(to: layout.current + 5, in: layout.version))
        bookmark.turned(to: layout.place)
        let page = layout.current
        #expect(try #require(bookmark.place).character > 0)

        for _ in 0..<3 {
            await lay(.long, style: .print, isSpread: true, at: bookmark.place)
            await lay(.long, at: bookmark.place)
        }

        #expect(layout.current == page)
    }

    @Test func aBookOpensAtItsFirstChapterAndAnEmptyOneAtItsTitle() async {
        await lay(SampleStories.book, at: nil)
        #expect(layout.place == BookPlace(passage: "p-stairs"))

        await lay(Book(title: "New"), at: BookPlace(passage: "p-gone"))
        #expect(layout.pages[layout.current].content == .title)
    }

    @Test func theTitlePageStaysInViewWhenThePhoneIsTurned() async {
        let bookmark = Bookmark(BookPlace(passage: "p-loaf"))
        await lay(SampleStories.book, at: bookmark.place)
        #expect(layout.turned(to: 1, in: layout.version))

        await lay(SampleStories.book, isSpread: true, at: bookmark.place)
        #expect(layout.visible.contains { $0.content == .title })
        await lay(SampleStories.book, at: bookmark.place)
        #expect(layout.visible.map(\.content) == [.title])

        layout.open(BookPlace(passage: "p-new"))
        await lay(SampleStories.book, at: bookmark.place)
        #expect(shows("p-loaf"))
    }

    @Test func aTurnOfAnEarlierLayoutIsIgnored() async {
        await lay(SampleStories.book, at: nil)
        let old = layout.version
        await lay(SampleStories.book, isSpread: true, at: nil)
        let page = layout.current

        #expect(!layout.turned(to: 3, in: old))
        #expect(layout.current == page)
        #expect(layout.turned(to: 3, in: layout.version))
        #expect(layout.current == 2)
    }

    @Test func turningStopsAtBothEndsOfTheBook() async {
        await lay(SampleStories.book, isSpread: true, at: nil)

        layout.turn(by: 100)
        #expect(layout.current == 4)
        layout.turn(by: -1)
        layout.turn(by: -1)
        layout.turn(by: -1)

        #expect(layout.current == 0)
        #expect(layout.place == nil)
    }

    @Test func aChapterIsFoundAgainFromTheTitlePage() async {
        let bookmark = Bookmark()
        await lay(SampleStories.book, at: nil)
        bookmark.turn(to: "p-stairs")
        layout.turn(by: -1)
        bookmark.turned(to: layout.place)
        #expect(layout.place == nil)

        bookmark.turn(to: "p-stairs")

        #expect(bookmark.requests == 2)
        layout.open(bookmark.place)
        #expect(layout.place == BookPlace(passage: "p-stairs"))
    }

    @Test func onlyWideSpaceShowsTwoPages() {
        #expect(!space(402, 874).isSpread)
        #expect(space(733, 515).isSpread)
        #expect(space(1180, 820).isSpread)
        #expect(!space(820, 1180).isSpread)
    }

    @Test func aPhoneOnItsSideKeepsTheTextClearOfTheIsland() {
        let style = space(874, 402, side: 62).style

        #expect(style.margins.right > 62)
        #expect(style.facing.margins.left == style.margins.right)
        #expect(style.facing.margins.right == style.margins.left)
        #expect(space(402, 874, side: 62).style.margins.right < 62)
    }

    private func lay(_ book: Book, style: PageStyle = .phone, isSpread: Bool = false, at place: BookPlace?) async {
        await layout.update(book, style: style, isSpread: isSpread) { place }
    }

    private func shows(_ passage: Passage.ID) -> Bool {
        layout.pages[layout.current...].prefix(layout.step).contains { $0.holds(passage, before: .max) }
    }

    private func space(_ width: Double, _ height: Double, side: Double = 0) -> PageSpace {
        PageSpace(
            size: CGSize(width: width, height: height),
            safeArea: EdgeInsets(top: 0, leading: side, bottom: 0, trailing: side), bodySize: 18, purpose: .reading
        )
    }
}

private extension Book {
    /// One passage of many pages.
    static let long = Book(title: "Long", acts: [Act(id: "a", title: "One", passages: [
        Passage(id: "p", text: (0..<3_000).map { "word\($0)" }.joined(separator: " ")),
    ])])
}

private extension PageStyle {
    static let phone = PageStyle.screen(size: CGSize(width: 390, height: 844), safeArea: .zero, bodySize: 18)
}
