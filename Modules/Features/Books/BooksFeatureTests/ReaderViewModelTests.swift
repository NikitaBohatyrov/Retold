import Domain
import Library
import PreviewSupport
import Publishing
import Testing
import UIKit
@testable import BooksFeature

struct ReaderViewModelTests {
    @Test func turningThePhoneKeepsThePlace() async throws {
        let viewModel = try await makeViewModel()
        await viewModel.layOut(style: .phone, isSpread: false)
        let last = try #require(viewModel.pages.last)
        viewModel.current = last.id
        let passage = try #require(last.passageIDs.first)

        await viewModel.layOut(style: .print, isSpread: true)

        let open = viewModel.pages[viewModel.current...].prefix(2).flatMap(\.passageIDs)
        #expect(viewModel.current.isMultiple(of: 2))
        #expect(open.contains(passage))
    }

    @Test func onlyAPassageWhoseRecordingIsKeptCanBeHeard() async throws {
        let viewModel = try await makeViewModel(recordings: SampleStories.recordings.filter { $0.id != "r-bakery" })

        #expect(viewModel.canPlay("p-fog"))
        #expect(!viewModel.canPlay("p-loaf"))
    }

    @Test func tappingAPassageAgainStopsIt() async throws {
        let viewModel = try await makeViewModel()

        await viewModel.toggle("p-fog")
        #expect(viewModel.playing == "p-fog")
        await viewModel.toggle("p-fog")
        #expect(viewModel.playing == nil)
    }

    private func makeViewModel(recordings: [Recording] = SampleStories.recordings) async throws -> ReaderViewModel {
        let books = BookStore(repository: InMemoryBookRepository([SampleStories.book]))
        let repository = InMemoryRecordingRepository(recordings)
        let store = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
        try await books.load()
        try await store.load()
        return ReaderViewModel(
            id: "b-harbour", books: books, recordings: store, player: PlayedVoicePlayer(), onClose: {}
        )
    }
}

private extension PageStyle {
    static let phone = PageStyle.screen(size: CGSize(width: 390, height: 844), safeArea: .zero, bodySize: 18)
}
