import Domain
import Foundation

#if DEBUG
/// Keeps books and covers in memory only.
public actor InMemoryBookRepository: BookRepository {
    private var kept: [Book]
    private var photos: [Book.ID: Data] = [:]

    public init(_ books: [Book] = []) {
        kept = books
    }

    public func books() -> [Book] {
        kept.sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ book: Book) {
        kept.removeAll { $0.id == book.id }
        kept.append(book)
    }

    public func delete(_ id: Book.ID) {
        kept.removeAll { $0.id == id }
        photos[id] = nil
    }

    public func coverPhoto(of id: Book.ID) -> Data? {
        photos[id]
    }

    public func saveCoverPhoto(_ photo: Data?, of id: Book.ID) {
        photos[id] = photo
    }
}
#endif
