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

        viewModel.place = "p-loaf"

        #expect(viewModel.chapter?.id == "a-bread")
        #expect(viewModel.unusedRecordings.map(\.id) == ["r-boat"])
    }

    private func makeViewModel(
        recordings: [Recording] = SampleStories.recordings, player: PlayedVoicePlayer = PlayedVoicePlayer()
    ) async throws -> ReaderViewModel {
        let books = BookStore(repository: InMemoryBookRepository([SampleStories.book]))
        let repository = InMemoryRecordingRepository(recordings)
        let store = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
        try await books.load()
        try await store.load()
        return ReaderViewModel(
            id: "b-harbour", books: books, recordings: store, player: player,
            places: ReadingPlaces(defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard),
            outputs: .init(onEditDetails: {}, onWrite: { _ in }, onPrint: {}, onClose: {})
        )
    }
}
