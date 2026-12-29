import Domain
import Foundation
import Observation

/// Every book in the app with its cover photo.
@Observable
public final class BookStore {
    public private(set) var books: [Book] = []
    public private(set) var photos: [Book.ID: Data] = [:]
    public private(set) var isLoaded = false

    @ObservationIgnored private let repository: any BookRepository

    public init(repository: any BookRepository) {
        self.repository = repository
    }

    public func load() async throws {
        guard !isLoaded else { return }
        books = try await repository.books()
        for book in books {
            photos[book.id] = try await repository.coverPhoto(of: book.id)
        }
        isLoaded = true
    }

    public func save(_ book: Book) async throws {
        try await repository.save(book)
        if let index = books.firstIndex(where: { $0.id == book.id }) {
            books[index] = book
        } else {
            books.insert(book, at: 0)
        }
    }

    public func setPhoto(_ photo: Data?, of id: Book.ID) async throws {
        try await repository.saveCoverPhoto(photo, of: id)
        photos[id] = photo
    }

    public func delete(_ id: Book.ID) async throws {
        try await repository.delete(id)
        books.removeAll { $0.id == id }
        photos[id] = nil
    }

    public func books(using recording: Recording.ID) -> [Book] {
        books.filter { book in
            // A recording that was worked in only halfway is not among the book's own yet.
            book.recordingIDs.contains(recording)
                || book.passages.contains { $0.sources.contains { $0.recordingID == recording } }
        }
    }

    public subscript(id: Book.ID) -> Book? {
        books.first { $0.id == id }
    }
}
