import Domain
import SwiftUI

/// Writes a book as an A5 PDF with its cover first. Text stays text, so it prints sharp at any size.
public struct PrintExporter {
    public init() {}

    public func export(_ book: Book, photo: UIImage?, to folder: URL = .temporaryDirectory) async throws -> URL {
        let style = PageStyle.print
        let pages = await Paginator(style: style).pages(of: book)
        // A cancelled layout stops halfway, and half a book must not be printed.
        try Task.checkCancellation()
        let url = folder.appending(path: FileName.make(book.title, extension: "pdf"))
        var box = CGRect(origin: .zero, size: style.size)
        let info = [kCGPDFContextTitle: book.title, kCGPDFContextAuthor: book.author] as CFDictionary
        guard let context = CGContext(url as CFURL, mediaBox: &box, info) else { throw CocoaError(.fileWriteUnknown) }
        for page in pages {
            let view = BookPageView(page: page, book: book, photo: photo, style: style)
                .environment(\.colorScheme, .light)
            let renderer = ImageRenderer(content: view)
            renderer.proposedSize = ProposedViewSize(style.size)
            context.beginPDFPage(nil)
            renderer.render { _, draw in draw(context) }
            context.endPDFPage()
            await Task.yield()
        }
        context.closePDF()
        return url
    }
}
