import Domain
import Foundation

/// A disk with no room for the first book saved to it.
actor FullDisk: BookRepository {
    private let kept: [Book]
    private var isFull = true

    init(books: [Book]) {
        kept = books
    }

    func books() -> [Book] { kept }

    func save(_ book: Book) throws {
        defer { isFull = false }
        if isFull { throw CocoaError(.fileWriteOutOfSpace) }
    }

    func delete(_ id: Book.ID) {}
    func coverPhoto(of id: Book.ID) -> Data? { nil }
    func saveCoverPhoto(_ photo: Data?, of id: Book.ID) {}
}
