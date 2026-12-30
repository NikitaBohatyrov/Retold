import CoreTransferable
import Domain
import UIKit

/// A book to share as a PDF. The file is made only once the reader picks where to send it.
public nonisolated struct PrintableBook: Transferable {
    private let book: Book
    private let photo: Data?

    public init(book: Book, photo: Data?) {
        self.book = book
        self.photo = photo
    }

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { item in
            let photo = item.photo.flatMap(UIImage.init(data:))
            return SentTransferredFile(try await PrintExporter().export(item.book, photo: photo))
        }
    }
}
