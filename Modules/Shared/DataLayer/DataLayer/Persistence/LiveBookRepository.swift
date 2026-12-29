import Domain
import Foundation
import OSLog

/// Keeps each book in a folder of its own: `book.md`, the manuscript, and `cover.jpg`.
public actor LiveBookRepository: BookRepository {
    private static let log = Logger(subsystem: "com.retold.app", category: "books")
    private let files: ProtectedFolder

    public init(root: URL = .documentsDirectory) {
        files = ProtectedFolder(url: root.appending(path: "Books", directoryHint: .isDirectory))
    }

    public func books() throws -> [Book] {
        try files.names().compactMap { name in
            do {
                guard let data = try files.read("book.md", in: name) else { return nil }
                return try ManuscriptCodec.book(from: String(decoding: data, as: UTF8.self))
            } catch {
                Self.log.error("Skipped book \(name): \(String(describing: error))")
                return nil
            }
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ book: Book) throws {
        try files.write(Data(ManuscriptCodec.markdown(book).utf8), to: "book.md", in: book.id)
    }

    public func delete(_ id: Book.ID) throws {
        try files.delete(id)
    }

    public func coverPhoto(of id: Book.ID) throws -> Data? {
        try files.read("cover.jpg", in: id)
    }

    public func saveCoverPhoto(_ photo: Data?, of id: Book.ID) throws {
        if let photo {
            try files.write(photo, to: "cover.jpg", in: id)
        } else {
            try files.delete("\(id)/cover.jpg")
        }
    }
}
