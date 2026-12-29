import Domain
import Foundation
import PreviewSupport
import Testing
@testable import DataLayer

struct RepositoryTests {
    private let root = URL.temporaryDirectory.appending(path: UUID().uuidString)

    @Test func booksComeBackNewestFirst() async throws {
        let repository = LiveBookRepository(root: root)
        var newer = Book.fixture
        newer.id = "b-two"
        newer.createdAt = Book.fixture.createdAt.addingTimeInterval(60)
        try await repository.save(.fixture)
        try await repository.save(newer)

        #expect(try await repository.books() == [newer, .fixture])
    }

    @Test func removingACoverKeepsTheBook() async throws {
        let repository = LiveBookRepository(root: root)
        try await repository.save(.fixture)
        try await repository.saveCoverPhoto(Data([1, 2]), of: "b-one")
        #expect(try await repository.coverPhoto(of: "b-one") == Data([1, 2]))

        try await repository.saveCoverPhoto(nil, of: "b-one")

        #expect(try await repository.coverPhoto(of: "b-one") == nil)
        #expect(try await repository.books().count == 1)
    }
}
