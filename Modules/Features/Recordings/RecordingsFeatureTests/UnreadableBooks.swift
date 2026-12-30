import Domain
import Foundation

/// A folder of books that can't be opened.
actor UnreadableBooks: BookRepository {
    func books() throws -> [Book] { throw CocoaError(.fileReadNoPermission) }
    func save(_ book: Book) {}
    func delete(_ id: Book.ID) {}
    func coverPhoto(of id: Book.ID) -> Data? { nil }
    func saveCoverPhoto(_ photo: Data?, of id: Book.ID) {}
}
