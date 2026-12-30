import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import BooksFeature

struct TalkViewModelTests {
    private let books = BookStore(repository: InMemoryBookRepository([SampleStories.book]))

    @Test func closingWithoutChangesJustCloses() async throws {
        var closings: [Passage.ID?] = []
        let viewModel = try await makeViewModel { closings.append($0) }

        viewModel.close()

        #expect(!viewModel.isAskingToClose)
        #expect(closings == [nil])
    }

    @Test func closingWithChangesAsksFirst() async throws {
        var closings: [Passage.ID?] = []
        let viewModel = try await makeViewModel { closings.append($0) }
        try await rewrite("p-fog", in: viewModel)

        viewModel.close()

        #expect(viewModel.isAskingToClose)
        #expect(closings.isEmpty)
        await viewModel.keepAndClose()
        #expect(closings == ["p-fog"])
        #expect(books["b-harbour"]?.acts[0].passages[1].text == "Fog.")
    }

    @Test func discardedChangesNeverReachTheBook() async throws {
        let viewModel = try await makeViewModel()
        try await rewrite("p-fog", in: viewModel)
        viewModel.review()

        viewModel.discard()

        #expect(!viewModel.isReviewing)
        #expect(!viewModel.talk.hasChanges)
        #expect(books["b-harbour"] == SampleStories.book)
    }

    @Test func theReviewMarksWhatIsNewAndBeforeMarksWhatIsGone() async throws {
        let viewModel = try await makeViewModel()
        try await rewrite("p-fog", in: viewModel)
        _ = try await viewModel.talk.perform("remove_passage", ToolArguments(["id": "p-loaf"]))

        viewModel.review()

        #expect(viewModel.marks == ["p-fog"])
        #expect(viewModel.bookmark.place?.passage == "p-fog")
        viewModel.showsBefore = true
        #expect(viewModel.marks == ["p-fog", "p-loaf"])
        #expect(viewModel.book == SampleStories.book)
    }

    @Test func changesThatCannotBeSavedStay() async throws {
        let books = BookStore(repository: FullDisk(books: [SampleStories.book]))
        var closings = 0
        let viewModel = try await makeViewModel(books: books) { _ in closings += 1 }
        try await rewrite("p-fog", in: viewModel)

        await viewModel.keepAndClose()

        #expect(viewModel.isShowingSaveError)
        #expect(viewModel.saveError.contains("free space"))
        #expect(viewModel.talk.hasChanges)
        #expect(closings == 0)
    }

    @Test func aBookChangedElsewhereIsNotOverwritten() async throws {
        let viewModel = try await makeViewModel()
        try await rewrite("p-fog", in: viewModel)
        var other = SampleStories.book
        other.title = "Changed in another window"
        try await books.save(other)

        await viewModel.keep()

        #expect(viewModel.isShowingSaveError)
        #expect(viewModel.talk.hasChanges)
        #expect(books["b-harbour"] == other)
    }

    @Test func endingARuleSavesOnlyThat() async throws {
        var book = SampleStories.book
        book.rules = ["No names."]
        let books = BookStore(repository: InMemoryBookRepository([book]))
        let viewModel = try await makeViewModel(books: books)
        try await rewrite("p-fog", in: viewModel)

        await viewModel.remove("No names.")

        #expect(books["b-harbour"] == SampleStories.book)
        #expect(viewModel.talk.draft.rules.isEmpty)
        #expect(viewModel.talk.changes.count == 1)
    }

    @Test func everyToolHasWordsForTheReader() async throws {
        let setup = try await makeViewModel().setup

        #expect(Set(setup.toolLabels.keys) == Set(setup.tools.map(\.name)))
    }

    @Test func whatNoPageShowsIsSaidInWords() {
        let passage = Passage(text: "I still do it.")
        let changes: [BookChange] = [
            .added(passage, actTitle: "Bread"), .removedAct(id: "a-one", title: "The sea"),
            .removed(passage, actTitle: "The sea"), .removed(passage, actTitle: "Bread"), .newRule("No names."),
        ]

        #expect(changes.unseen == [
            "Chapter taken out: “The sea”", "Taken out of “Bread”: I still do it.", "New rule: No names.",
        ])
    }

    private func rewrite(_ id: Passage.ID, in viewModel: TalkViewModel) async throws {
        _ = try await viewModel.talk.perform("read_passages", ToolArguments(["ids": id]))
        _ = try await viewModel.talk.perform("edit_passage", ToolArguments(["id": id, "text": "Fog."]))
    }

    private func makeViewModel(
        books: BookStore? = nil, onDone: @escaping (Passage.ID?) -> Void = { _ in }
    ) async throws -> TalkViewModel {
        let books = books ?? self.books
        let repository = InMemoryRecordingRepository(SampleStories.recordings)
        let recordings = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
        try await recordings.load()
        try await books.load()
        return TalkViewModel(
            book: try #require(books["b-harbour"]), books: books, recordings: recordings,
            write: WriteBookUseCase(assistant: PlayedWritingAssistant { _, _ in "Done" }), onDone: onDone
        )
    }
}
