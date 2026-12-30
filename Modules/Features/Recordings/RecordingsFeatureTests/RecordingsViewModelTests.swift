import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import RecordingsFeature

@Suite(.timeLimit(.minutes(1)))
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
        let store = makeStore([silent, told("r-told", daysAgo: 1)], transcriber: PlayedTranscriber([]))
        let viewModel = makeViewModel(store)
        await viewModel.load()
        await store.finishWork()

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

    @Test func theRowsShowWhatIsWorkedOnAndWhatWaits() async {
        let gate = PlayedGate()
        let store = makeStore(
            [Recording(id: "r-new", duration: 60), Recording(id: "r-old", createdAt: .distantPast, duration: 60)],
            transcriber: PlayedTranscriber(gate: gate)
        )
        let viewModel = makeViewModel(store)

        await viewModel.load()
        #expect(viewModel.rows.map(\.work) == ["Waiting for its turn", "Listening to it…"])

        await gate.open()
        await store.finishWork()
        #expect(viewModel.rows.map(\.title) == ["The house by the sea", "The house by the sea"])
        #expect(viewModel.rows.map(\.work) == [nil, nil])
    }

    @Test(arguments: [DomainError.speechModelMissing, .speechModelNotReady])
    func aModelThatFailedCanBeTriedAgainAndTheRecordingsGoOn(failure: DomainError) async {
        let store = makeStore(
            [Recording(id: "r-one", duration: 60)],
            transcriber: PlayedTranscriber(failures: [failure])
        )
        let speech = makeSpeech(failures: [failure])
        await speech.prepare()
        let viewModel = makeViewModel(store, speech: speech)
        await viewModel.load()
        await store.finishWork()
        #expect(viewModel.speechModel == .failed(SpeechSetup.explanation(of: failure)))
        #expect(viewModel.rows.first?.failure != nil)

        await viewModel.downloadSpeechModel()
        await store.finishWork()

        #expect(viewModel.speechModel == nil)
        #expect(store["r-one"]?.stage == .ready)
    }

    @Test func aStoryToldBeforeTheModelIsThereWaitsForIt() async {
        let gate = PlayedGate()
        let store = makeStore([], transcriber: PlayedTranscriber(download: { report in
            report(0.4)
            await gate.pass()
        }))
        let speech = makeSpeech()
        let viewModel = makeViewModel(store, speech: speech)
        await viewModel.load()
        await viewModel.resumeSpeech()
        #expect(viewModel.speechModel == .missing(megabytes: 217))

        let story = Recording(id: "r-first", duration: 60)
        _ = try? await store.begin(story)
        await store.finish(story)
        await gate.reached()
        await Task { @MainActor in }.value
        #expect(viewModel.speechModel == .downloading(0.4))
        #expect(viewModel.rows.first?.work?.contains("Waiting for the speech model") == true)

        await gate.open()
        await store.finishWork()
        #expect(store["r-first"]?.stage == .ready)
    }

    @Test func aDownloadedModelIsStillBeingSetUp() {
        #expect(SpeechModelRow.State(share: 0.99) == .downloading(0.99))
        #expect(SpeechModelRow.State(share: 1) == .settingUp)
    }

    @Test func troubleWithTheBooksNeverHidesTheStories() async {
        let store = makeStore([told("r-sea", daysAgo: 1)])
        let viewModel = makeViewModel(store, books: BookStore(repository: UnreadableBooks()))

        await viewModel.load()

        #expect(viewModel.rows.map(\.id) == ["r-sea"])
        #expect(viewModel.isShowingError)
        #expect(!viewModel.error.contains("NSCocoaErrorDomain"))
    }

    private func told(_ id: String, daysAgo: Double, _ words: String = "We lived by the sea") -> Recording {
        var recording = Recording(id: id, createdAt: .now.addingTimeInterval(-86_400 * daysAgo), duration: 60)
        recording.transcript = [TranscriptLine(start: 0, end: 5, text: words)]
        recording.digest = RecordingDigest(title: id, summary: "")
        recording.stage = .ready
        return recording
    }

    private func makeSpeech(failures: [any Error] = []) -> SpeechSetup {
        SpeechSetup(
            models: PlayedSpeechModels(step: .zero, failures: failures),
            defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard
        )
    }

    private func makeStore(
        _ recordings: [Recording], transcriber: PlayedTranscriber = PlayedTranscriber()
    ) -> RecordingStore {
        let repository = InMemoryRecordingRepository(recordings)
        return RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: transcriber, digester: PlayedDigester()
        ))
    }

    private func makeViewModel(
        _ recordings: [Recording], onMakeBook: @escaping ([Recording.ID]) -> Void = { _ in }
    ) -> RecordingsViewModel {
        makeViewModel(makeStore(recordings), onMakeBook: onMakeBook)
    }

    private func makeViewModel(
        _ store: RecordingStore, speech: SpeechSetup = SpeechSetup(models: PlayedSpeechModels()),
        books: BookStore = BookStore(repository: InMemoryBookRepository([.fixture])),
        onMakeBook: @escaping ([Recording.ID]) -> Void = { _ in }
    ) -> RecordingsViewModel {
        RecordingsViewModel(
            store: store, books: books, speech: speech,
            outputs: .init(
                onRecord: {}, onOpen: { _ in }, onMakeBook: onMakeBook, onAddToBook: { _, _ in }, onSelecting: { _ in }
            )
        )
    }
}
