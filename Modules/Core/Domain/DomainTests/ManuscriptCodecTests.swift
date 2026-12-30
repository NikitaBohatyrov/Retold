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

    @Test(arguments: ["<!--", "<\\!--", "<\\\\!-- and <!--", "a < b"])
    func aCommentThatWasEscapedBeforeIsNotUnescapedTwice(text: String) throws {
        var book = Book.fixture
        book.acts[0].passages[0].text = text

        #expect(try ManuscriptCodec.book(from: ManuscriptCodec.markdown(book)) == book)
    }

    @Test func aNewBookIsTheSameAfterItWasReadBack() throws {
        let book = Book(title: "New")

        #expect(try ManuscriptCodec.book(from: ManuscriptCodec.markdown(book)) == book)
    }

    @Test func aPassageToldTwiceKeepsBothTellings() throws {
        var book = Book.fixture
        book.acts[0].passages[0].sources.append(.init(recordingID: "r-two", start: 10, end: 80))

        let markdown = ManuscriptCodec.markdown(book)

        #expect(markdown.contains("<!-- p:p-one rec:r-one,r-two t:04:12-05:30,00:10-01:20 when:2003-summer -->"))
        #expect(try ManuscriptCodec.book(from: markdown) == book)
    }

    @Test func aDamagedMetadataLineLosesOnlyWhatIsDamaged() throws {
        let markdown = """
        <!-- book:b-one : -->
        # My Life

        <!-- p:p-one rec:r-one,r-two t:999999999999999999:00-05:30,00:10-01:20 -->
        The workshop.
        """

        let passage = try #require(try ManuscriptCodec.book(from: markdown).passages.first)

        #expect(passage.sources == [.init(recordingID: "r-two", start: 10, end: 80)])
        #expect(passage.text == "The workshop.")
    }

    @Test func whatCameFromTheChatAndTheRulesSurviveTheRoundTrip() throws {
        var book = Book.fixture
        book.rules = ["Never use my brother's real name.", "<!-- act:a-fake --> is not an act."]
        book.acts[1].passages[0].isFromChat = true

        let markdown = ManuscriptCodec.markdown(book)

        #expect(markdown.contains("<!-- p:p-three when:2010 chat:yes -->"))
        #expect(try ManuscriptCodec.book(from: markdown) == book)
    }

    @Test func aBookFromBeforeTheChatHasNoRules() throws {
        let book = try ManuscriptCodec.book(from: """
        <!-- book:b-one tone:warm cover:moss created:1790000000 recs:r-one -->
        # My Life

        <!-- author -->
        Vera Lind

        <!-- act:a-one -->
        ## The workshop

        <!-- p:p-one rec:r-one t:04:12-05:30 -->
        The workshop smelled of pine.
        """)

        #expect(book.rules.isEmpty)
        #expect(book.author == "Vera Lind")
        #expect(book.passages.map(\.isFromChat) == [false])
    }

    @Test func textThatIsNotAManuscriptIsRefused() {
        #expect(throws: ManuscriptError.notAManuscript) { try ManuscriptCodec.book(from: "# Hello") }
    }

    @Test(arguments: [("04:12", 252.0), ("1:04:12", 3852.0), ("00:00", 0.0)])
    func timecodesReadAndWrite(text: String, seconds: Double) {
        #expect(Timecode.seconds(text) == seconds)
        #expect(Timecode.text(seconds) == text)
    }

    @Test(arguments: ["4", "04:75", "a:10", "-1:20", "", "999999999999999999:00", "9223372036854775807:59:59"])
    func badTimecodesAreRefused(text: String) {
        #expect(Timecode.seconds(text) == nil)
    }
}
