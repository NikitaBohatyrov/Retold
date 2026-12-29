import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import RecordingsFeature

struct RecorderViewModelTests {
    private let recorder = PlayedVoiceRecorder()
    private let repository = InMemoryRecordingRepository()
    private let store: RecordingStore
    private let speech: SpeechSetup

    init() {
        store = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
        speech = SpeechSetup(
            models: PlayedSpeechModels(step: .zero), defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard
        )
        speech.language = "en"
    }

    @Test func aFinishedStoryIsKeptInTheChosenLanguage() async {
        var closed = 0
        let viewModel = makeViewModel { closed += 1 }
        await viewModel.start()
        viewModel.language = "uk"

        await viewModel.finish()
        await viewModel.finish()
        await store.finishWork()

        #expect(closed == 1)
        #expect(store.recordings.map(\.language) == ["uk"])
        #expect(store.recordings.map(\.duration) == [83])
        #expect(await repository.recordings().map(\.stage) == [.ready])
    }

    @Test func aStoryThatCannotBeSavedIsStillInTheList() async {
        let viewModel = makeViewModel()
        await viewModel.start()
        await repository.failSaves(with: CocoaError(.fileWriteOutOfSpace))

        await viewModel.finish()

        #expect(store.recordings.map(\.failure) == [.diskFull])
        // What is on disk is enough to bring the story back after a relaunch.
        #expect(await repository.recordings().map(\.stage) == [.recording])
    }

    @Test func aDeniedMicrophoneLeavesNothingBehind() async {
        recorder.startFailure = .microphoneDenied
        let viewModel = makeViewModel()

        await viewModel.start()
        #expect(viewModel.problem == .cantStart(.microphoneDenied))
        await viewModel.discard()

        #expect(await repository.recordings().isEmpty)
        #expect(store.recordings.isEmpty)
    }

    @Test func aMicrophoneThatIsStillTakenKeepsTheStoryPaused() async {
        let viewModel = makeViewModel()
        await viewModel.start()
        viewModel.togglePause()
        recorder.resumeFailure = .recordingFailed

        viewModel.togglePause()
        #expect(viewModel.problem == .cantGoOn(.recordingFailed))
        #expect(viewModel.isPaused)

        await viewModel.finish()
        #expect(store.recordings.map(\.duration) == [83])
    }

    @Test func aRecorderThatStoppedByItselfHasAStoryToFinish() async {
        let viewModel = makeViewModel()
        await viewModel.start()

        recorder.breakDown(kept: 53)
        #expect(viewModel.isBroken)
        viewModel.recorderBrokeDown()
        #expect(viewModel.problem?.message.contains("0:53") == true)
        await viewModel.finish()

        #expect(store.recordings.map(\.duration) == [53])
    }

    @Test func aStoryOfWhichNothingWasKeptIsNotCalledKept() async {
        let viewModel = makeViewModel()
        await viewModel.start()

        recorder.breakDown(kept: 0)
        viewModel.recorderBrokeDown()

        #expect(viewModel.problem?.message.contains("None of this story") == true)
    }

    @Test func aFullPhoneIsNotBlamedOnTheMicrophone() {
        #expect(!RecorderViewModel.Problem.cantGoOn(.diskFull).message.contains("microphone"))
        #expect(RecorderViewModel.Problem.cantGoOn(.recordingFailed).message.contains("microphone"))
    }

    @Test func aDiscardedStoryIsNotKept() async {
        var isClosed = false
        let viewModel = makeViewModel { isClosed = true }
        await viewModel.start()

        await viewModel.discard()

        #expect(isClosed)
        #expect(recorder.phase == .idle)
        #expect(await repository.recordings().isEmpty)
    }

    @Test func aStoryThatCannotBeDiscardedSaysSo() async {
        var isClosed = false
        let viewModel = makeViewModel { isClosed = true }
        await viewModel.start()
        await repository.failDeletes(with: CocoaError(.fileWriteUnknown))

        await viewModel.discard()
        #expect(viewModel.problem == .cantDelete)
        #expect(!isClosed)

        await repository.failDeletes(with: nil)
        await viewModel.discard()
        #expect(isClosed)
        #expect(await repository.recordings().isEmpty)
    }

    @Test func aStoryDiscardedBeforeTheMicrophoneIsAllowedIsNotRecorded() async {
        let permission = PlayedGate()
        recorder.permission = permission
        let viewModel = makeViewModel()
        async let start: Void = viewModel.start()
        await permission.reached()

        await viewModel.discard()
        await permission.open()
        await start

        #expect(recorder.phase == .idle)
        #expect(await repository.recordings().isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func anOlderStoryGoesOnWhenANewOneBringsTheModel() async {
        let waiting = Recording(id: "r-waiting", createdAt: .distantPast, duration: 60)
        let repository = InMemoryRecordingRepository([waiting])
        let store = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(failures: [DomainError.speechModelMissing]),
            digester: PlayedDigester()
        ))
        try? await store.load()
        await store.finishWork()
        #expect(store["r-waiting"]?.failure == .speechModelMissing)
        speech.language = "ru"
        let viewModel = RecorderViewModel(recorder: recorder, store: store, speech: speech) {}
        await viewModel.start()

        await viewModel.finish()
        while store["r-waiting"]?.stage != .ready, !Task.isCancelled { await Task.yield() }

        #expect(store["r-waiting"]?.stage == .ready)
    }

    private func makeViewModel(onDone: @escaping () -> Void = {}) -> RecorderViewModel {
        RecorderViewModel(recorder: recorder, store: store, speech: speech, onDone: onDone)
    }
}
