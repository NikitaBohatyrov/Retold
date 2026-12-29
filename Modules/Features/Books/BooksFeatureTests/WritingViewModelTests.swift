import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import BooksFeature

struct WritingViewModelTests {
    private let books = BookStore(repository: InMemoryBookRepository([SampleStories.book]))
    private let repository = InMemoryRecordingRepository(SampleStories.recordings)

    @Test func theBookChangesOnlyWhenTheDraftIsKept() async throws {
        let viewModel = try await makeViewModel(SampleStories.assistant(pace: .zero))

        await viewModel.run()

        #expect(viewModel.state == .review)
        #expect(viewModel.changes.count == 3)
        #expect(viewModel.marks.contains(try #require(viewModel.bookmark.place).passage))
        #expect(viewModel.book?.acts.count == 3)
        #expect(books["b-harbour"]?.acts.count == 2)
        await viewModel.keep()
        #expect(books["b-harbour"]?.acts.map(\.title).last == "The boat with no name")
        #expect(books["b-harbour"]?.recordingIDs.contains("r-boat") == true)
    }

    @Test func aMissingAccountAsksToConnectAndThenTriesAgain() async throws {
        let viewModel = try await makeViewModel(PlayedWritingAssistant { _, _ in throw WritingError.notConnected })

        await viewModel.run()

        guard case .failed(_, needsAccount: true) = viewModel.state else {
            Issue.record("Expected a missing account, got \(viewModel.state)")
            return
        }
        viewModel.connect()
        viewModel.retry()
        #expect(!viewModel.isConnecting)
        #expect(viewModel.attempt == 1)
    }

    @Test func aDraftThatCouldNotBeSavedCanBeKeptAgain() async throws {
        let books = BookStore(repository: FullDisk(books: [SampleStories.book]))
        let viewModel = try await makeViewModel(SampleStories.assistant(pace: .zero), books: books)
        await viewModel.run()
        let draft = viewModel.book

        await viewModel.keep()

        #expect(viewModel.isShowingSaveError)
        #expect(viewModel.state == .review)
        #expect(viewModel.book == draft)
        #expect(viewModel.attempt == 0)
        await viewModel.keep()
        #expect(books["b-harbour"] == draft)
    }

    @Test func tappingKeepTwiceClosesTheDraftOnce() async throws {
        var closings = 0
        let viewModel = try await makeViewModel(SampleStories.assistant(pace: .zero)) { closings += 1 }
        await viewModel.run()

        async let first: Void = viewModel.keep()
        async let second: Void = viewModel.keep()
        _ = await (first, second)

        #expect(closings == 1)
    }

    @Test func anAnswerWithoutChangesSaysSo() async throws {
        let viewModel = try await makeViewModel(PlayedWritingAssistant { _, _ in "Done" })

        await viewModel.run()

        #expect(viewModel.state == .unchanged)
    }

    private func makeViewModel(
        _ assistant: PlayedWritingAssistant, books: BookStore? = nil, onDone: @escaping () -> Void = {}
    ) async throws -> WritingViewModel {
        let books = books ?? self.books
        let recordings = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
        try await recordings.load()
        try await books.load()
        return WritingViewModel(
            job: .add(["r-boat"], to: "b-harbour"), books: books, recordings: recordings,
            write: WriteBookUseCase(assistant: assistant), onDone: { _ in onDone() }
        )
    }
}

/// A disk with no room for the first book saved to it.
private actor FullDisk: BookRepository {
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
