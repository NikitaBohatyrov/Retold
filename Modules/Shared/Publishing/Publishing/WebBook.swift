import CoreTransferable
import Domain

/// A book to share as one web page.
public nonisolated struct WebBook: Transferable {
    private let book: Book
    private let photo: Data?

    public init(book: Book, photo: Data?) {
        self.book = book
        self.photo = photo
    }

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .html) { item in
            SentTransferredFile(try WebExporter().export(item.book, photo: item.photo))
        }
    }
}
