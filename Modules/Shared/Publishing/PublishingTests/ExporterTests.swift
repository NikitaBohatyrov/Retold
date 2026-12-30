import Domain
import Foundation
import PDFKit
import PreviewSupport
import Testing
@testable import Publishing

struct ExporterTests {
    @Test func thePDFIsA5WithRealText() async throws {
        let url = try await PrintExporter().export(.fixture, photo: nil)
        let document = try #require(PDFDocument(url: url))

        #expect(document.pageCount == 4)
        let page = try #require(document.page(at: 2))
        #expect(abs(page.bounds(for: .mediaBox).width - 419.53) < 0.1)
        #expect(page.string?.contains("The workshop smelled of pine.") == true)
    }

    @Test func theWebCopyKeepsMetadataOutAndEscapesText() {
        var book = Book.fixture
        book.title = "Me & <script>alert(1)</script>"

        let html = WebExporter().html(book, photo: nil)

        #expect(html.contains("Me &amp; &lt;script&gt;alert(1)"))
        #expect(!html.contains("<script>alert"))
        for hidden in ["p-one", "r-one", "a-one", "04:12", "2003-summer"] {
            #expect(!html.contains(hidden))
        }
    }

    @Test(arguments: [("My/Life: a \"story\"", "My Life  a  story.pdf"), ("...", "Book.pdf")])
    func titlesMakeSafeFileNames(title: String, name: String) {
        #expect(FileName.make(title, extension: "pdf") == name)
    }
}
