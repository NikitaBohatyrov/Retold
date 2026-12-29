import Foundation
import PreviewSupport
import Testing
@testable import Domain

struct BookContextTests {
    @Test func anExcerptAddsTheNeighboursAcrossActs() {
        let excerpt = BookContext(book: .fixture).excerpt(of: ["p-two"])

        #expect(excerpt.contains("[context only, do not edit]\n<!-- p:p-one"))
        #expect(excerpt.contains("[context only, do not edit]\n<!-- p:p-three"))
        #expect(!excerpt.contains("[context only, do not edit]\n<!-- p:p-two"))
    }

    @Test func theFirstPassageHasOnlyTheOneAfterIt() {
        let excerpt = BookContext(book: .fixture).excerpt(of: ["p-one"])

        #expect(excerpt.contains("p:p-two"))
        #expect(!excerpt.contains("p:p-three"))
    }

    @Test func theOutlineShortensLongPassages() {
        var book = Book.fixture
        book.acts[0].passages[0].text = Array(repeating: "word", count: 200).joined(separator: " ")

        let line = BookContext(book: book).outline.split(separator: "\n")[1]

        #expect(line.count < 120)
        #expect(line.hasSuffix("…"))
    }

    @Test func aPauseStartsANewParagraph() {
        let paragraphs = RecordingMaterial.paragraphs([
            TranscriptLine(start: 0, end: 4, text: "We lived by the sea."),
            TranscriptLine(start: 4.3, end: 8, text: " It was loud. "),
            TranscriptLine(start: 12, end: 15, text: "Then we moved."),
        ])

        #expect(paragraphs.map(\.text) == ["We lived by the sea. It was loud.", "Then we moved."])
        #expect(paragraphs.map(\.start) == [0, 12])
    }
}
