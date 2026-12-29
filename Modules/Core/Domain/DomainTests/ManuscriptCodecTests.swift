import Foundation
import PreviewSupport
import Testing
@testable import Domain

struct ManuscriptCodecTests {
    @Test func aBookSurvivesTheRoundTrip() throws {
        let book = Book.fixture

        #expect(try ManuscriptCodec.book(from: ManuscriptCodec.markdown(book)) == book)
    }

    @Test func metadataStaysInCommentsAndTimesAreReadable() {
        let markdown = ManuscriptCodec.markdown(Book.fixture)

        #expect(markdown.contains("<!-- p:p-one rec:r-one t:04:12-05:30 when:2003-summer -->\nThe workshop"))
    }

    @Test func aCommentTypedIntoAPassageStaysText() throws {
        var book = Book.fixture
        book.acts[0].passages[0].text = "Before\n<!-- p:p-fake -->\nAfter\n# not a title"

        let read = try ManuscriptCodec.book(from: ManuscriptCodec.markdown(book))

        #expect(read == book)
    }

    @Test func textThatIsNotAManuscriptIsRefused() {
        #expect(throws: ManuscriptError.notAManuscript) { try ManuscriptCodec.book(from: "# Hello") }
    }

    @Test(arguments: [("04:12", 252.0), ("1:04:12", 3852.0), ("00:00", 0.0)])
    func timecodesReadAndWrite(text: String, seconds: Double) {
        #expect(Timecode.seconds(text) == seconds)
        #expect(Timecode.text(seconds) == text)
    }

    @Test(arguments: ["4", "04:75", "a:10", "-1:20", ""])
    func badTimecodesAreRefused(text: String) {
        #expect(Timecode.seconds(text) == nil)
    }
}
