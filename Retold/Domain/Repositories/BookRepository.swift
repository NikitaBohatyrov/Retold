import Foundation

/// Keeps books and their cover photos.
nonisolated protocol BookRepository: Sendable {
    /// Every book, newest first.
    func books() async throws -> [Book]
    func save(_ book: Book) async throws
    func delete(_ id: Book.ID) async throws
    func coverPhoto(of id: Book.ID) async throws -> Data?
    func saveCoverPhoto(_ photo: Data?, of id: Book.ID) async throws
}
