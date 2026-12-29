import Domain
import PreviewSupport
import Publishing
import Testing
import UIKit
@testable import BooksFeature

struct PageLayoutTests {
    @Test func unfoldingThePhoneKeepsThePlace() async {
        let layout = PageLayout()
        await layout.update(SampleStories.book, style: .phone, isSpread: false, place: "p-loaf")
        #expect(layout.visible.contains("p-loaf"))

        await layout.update(SampleStories.book, style: .print, isSpread: true, place: "p-loaf")

        #expect(layout.visible.contains("p-loaf"))
        #expect(layout.current.isMultiple(of: 2))
    }

    @Test func aBookOpensAtItsFirstChapterAndAnEmptyOneAtItsTitle() async {
        let layout = PageLayout()

        await layout.update(SampleStories.book, style: .phone, isSpread: false, place: nil)
        #expect(layout.visible.first == "p-stairs")

        await layout.update(Book(title: "New"), style: .phone, isSpread: false, place: "p-gone")
        #expect(layout.pages[layout.current].content == .title)
    }

    @Test func onlyWideSpaceShowsTwoPages() {
        func space(_ width: Double, _ height: Double) -> PageSpace {
            PageSpace(size: CGSize(width: width, height: height), safeArea: .init(), bodySize: 18, purpose: .reading)
        }

        #expect(!space(402, 874).isSpread)
        #expect(space(733, 515).isSpread)
        #expect(space(1180, 820).isSpread)
        #expect(!space(820, 1180).isSpread)
    }
}

private extension PageStyle {
    static let phone = PageStyle.screen(size: CGSize(width: 390, height: 844), safeArea: .zero, bodySize: 18)
}
