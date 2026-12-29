import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import BooksFeature

struct ReaderViewModelTests {
    @Test func onlyAPassageWhoseRecordingIsKeptCanBeHeard() async throws {
        let viewModel = try await makeViewModel(recordings: SampleStories.recordings.filter { $0.id != "r-bakery" })

        #expect(viewModel.canPlay("p-fog"))
        #expect(!viewModel.canPlay("p-loaf"))
    }

    @Test func aPassageToldTwiceIsHeardFromTheRecordingThatIsLeft() async throws {
        var book = SampleStories.book
        book.acts[1].passages[1].sources.append(.init(recordingID: "r-lighthouse", start: 30, end: 60))
        let player = PlayedVoicePlayer()
        let viewModel = try await makeViewModel(
            book: book, recordings: SampleStories.recordings.filter { $0.id != "r-bakery" }, player: player
        )

        await viewModel.toggle("p-loaf")

        #expect(player.playing == "p-loaf")
        #expect(player.time == 30)
    }

    @Test func aPassageThatCannotBePlayedSaysWhy() async throws {
        let viewModel = try await makeViewModel(player: SilentPlayer())

        await viewModel.toggle("p-fog")

        #expect(viewModel.isShowingError)
        #expect(viewModel.error == DomainError.notPlayed.explanation)
    }

    @Test func tappingAPassageAgainStopsIt() async throws {
        let player = PlayedVoicePlayer()
        let viewModel = try await makeViewModel(player: player)

        await viewModel.toggle("p-fog")
        #expect(player.playing == "p-fog")
        await viewModel.toggle("p-fog")
        #expect(player.playing == nil)
    }

    @Test func theMenuRetellsTheChapterInView() async throws {
        let viewModel = try await makeViewModel()
        #expect(viewModel.chapter?.id == "a-light")

        viewModel.bookmark.turned(to: BookPlace(passage: "p-loaf", character: 4))

        #expect(viewModel.chapter?.id == "a-bread")
        #expect(viewModel.unusedRecordings.map(\.id) == ["r-boat"])
    }

    private func makeViewModel(
        book: Book = SampleStories.book, recordings: [Recording] = SampleStories.recordings,
        player: any VoicePlayer = PlayedVoicePlayer()
    ) async throws -> ReaderViewModel {
        let books = BookStore(repository: InMemoryBookRepository([book]))
        let repository = InMemoryRecordingRepository(recordings)
        let store = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
        try await books.load()
        try await store.load()
        return ReaderViewModel(
            id: "b-harbour", books: books, recordings: store, player: player,
            bookmark: Bookmark(),
            outputs: .init(onEditDetails: {}, onWrite: { _ in }, onTalk: {}, onPrint: {}, onClose: {})
        )
    }
}
