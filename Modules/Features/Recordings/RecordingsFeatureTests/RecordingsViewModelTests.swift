import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import RecordingsFeature

struct RecordingsViewModelTests {
    @Test func selectedRecordingsMakeABookInTheOrderTheyWereTold() async {
        var made: [Recording.ID] = []
        let viewModel = makeViewModel([told("r-new", daysAgo: 1), told("r-old", daysAgo: 9)]) { made = $0 }
        await viewModel.load()
        viewModel.selection = ["r-new", "r-old"]

        viewModel.makeBook()

        #expect(made == ["r-old", "r-new"])
        #expect(viewModel.selection.isEmpty)
    }

    @Test func aRecordingWithoutWordsCannotGoInABook() async {
        let silent = Recording(id: "r-silent", duration: 3)
        let viewModel = makeViewModel([silent, told("r-told", daysAgo: 1)], transcriber: PlayedTranscriber([]))
        await viewModel.load()

        viewModel.selection = ["r-told"]
        #expect(viewModel.canUseSelection)
        viewModel.selection = ["r-told", "r-silent"]
        #expect(!viewModel.canUseSelection)
        #expect(viewModel.rows.first?.failure != nil)
    }

    @Test func searchReadsWhatWasSaid() async {
        let viewModel = makeViewModel([told("r-one", daysAgo: 1), told("r-two", daysAgo: 2, "The old tram")])
        await viewModel.load()

        viewModel.query = "tram"

        #expect(viewModel.rows.map(\.id) == ["r-two"])
    }

    @Test func deletingWarnsWhichBooksUseTheRecording() async {
        let viewModel = makeViewModel([told("r-one", daysAgo: 1), told("r-free", daysAgo: 2)])
        await viewModel.load()

        viewModel.askToDelete(["r-one"])
        #expect(viewModel.deleteWarning.contains("My Life"))
        viewModel.askToDelete(["r-free"])
        #expect(!viewModel.deleteWarning.contains("My Life"))

        await viewModel.delete()
        #expect(viewModel.rows.map(\.id) == ["r-one"])
    }

    @Test func aRecordingLeftHalfwayIsFinishedOnTheNextLaunch() async {
        let viewModel = makeViewModel([Recording(id: "r-half", duration: 60)])

        await viewModel.load()

        #expect(viewModel.rows.map(\.title) == ["The house by the sea"])
    }

    private func told(_ id: String, daysAgo: Double, _ words: String = "We lived by the sea") -> Recording {
        var recording = Recording(id: id, createdAt: .now.addingTimeInterval(-86_400 * daysAgo), duration: 60)
        recording.transcript = [TranscriptLine(start: 0, end: 5, text: words)]
        recording.digest = RecordingDigest(title: id, summary: "")
        recording.stage = .ready
        return recording
    }

    private func makeViewModel(
        _ recordings: [Recording], transcriber: PlayedTranscriber = PlayedTranscriber(),
        onMakeBook: @escaping ([Recording.ID]) -> Void = { _ in }
    ) -> RecordingsViewModel {
        let repository = InMemoryRecordingRepository(recordings)
        let store = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: transcriber, digester: PlayedDigester()
        ))
        return RecordingsViewModel(
            store: store, books: BookStore(repository: InMemoryBookRepository([.fixture])),
            speech: SpeechSetup(models: PlayedSpeechModels()),
            outputs: .init(
                onRecord: {}, onOpen: { _ in }, onMakeBook: onMakeBook, onAddToBook: { _, _ in }, onSelecting: { _ in }
            )
        )
    }
}
