import Domain
import PreviewSupport
import Testing
@testable import Library

struct BookStoreTests {
    @Test func aRecordingWorkedInHalfwayCountsAsUsed() async throws {
        var book = SampleStories.book
        book.acts[0].passages[0].sources = [.init(recordingID: "r-boat", start: 0, end: 60)]
        let store = BookStore(repository: InMemoryBookRepository([book]))
        try await store.load()

        #expect(store.books(using: "r-boat").map(\.id) == ["b-harbour"])
        #expect(store.books(using: "r-nowhere").isEmpty)
    }
}
