import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import BooksFeature

struct BookDetailsViewModelTests {
    private let repository = LockedCovers()

    /// The phone was locked while the shelf was read, so the book looks as if it had no photo.
    @Test func aPhotoThatCouldNotBeReadSurvivesANewTitle() async throws {
        let (viewModel, books) = try await makeViewModel()
        #expect(viewModel.photo == nil)

        viewModel.title = "The Lighthouse Years"
        await viewModel.save()

        #expect(books["b-harbour"]?.title == "The Lighthouse Years")
        #expect(await repository.photosSaved == 0)
    }

    @Test func aPhotoThatWasTakenOffIsDeleted() async throws {
        let (viewModel, _) = try await makeViewModel()

        viewModel.removePhoto()
        await viewModel.save()

        #expect(await repository.photosSaved == 1)
    }

    private func makeViewModel() async throws -> (BookDetailsViewModel, BookStore) {
        let books = BookStore(repository: repository)
        try await books.load()
        return (BookDetailsViewModel(
            id: "b-harbour", recordingCount: 0, books: books, onCancel: {}, onSaved: { _ in }
        ), books)
    }
}

/// Books whose cover photos can't be read now.
private actor LockedCovers: BookRepository {
    private(set) var photosSaved = 0

    func books() -> [Book] { [SampleStories.book] }
    func save(_ book: Book) {}
    func delete(_ id: Book.ID) {}
    func coverPhoto(of id: Book.ID) throws -> Data? { throw CocoaError(.fileReadNoPermission) }
    func saveCoverPhoto(_ photo: Data?, of id: Book.ID) { photosSaved += 1 }
}
