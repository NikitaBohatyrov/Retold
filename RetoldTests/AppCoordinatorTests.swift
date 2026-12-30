import AIConnect
import Domain
import Foundation
import Library
import PreviewSupport
import Testing
@testable import BooksFeature
@testable import OnboardingFeature
@testable import RecordingsFeature
@testable import Retold

struct AppCoordinatorTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard

    @Test func theIntroductionIsShownUntilItIsFinished() throws {
        let firstLaunch = makeCoordinator()
        try #require(firstLaunch.onboarding).skip()

        // The app was closed on the last step.
        let secondLaunch = makeCoordinator()
        let onboarding = try #require(secondLaunch.onboarding)
        onboarding.skip()
        onboarding.goOn()

        #expect(secondLaunch.onboarding == nil)
        #expect(makeCoordinator().onboarding == nil)
    }

    @Test func recordingsBecomeANewBookOnTheBooksTab() {
        let coordinator = makeCoordinator()

        coordinator.makeBook(from: ["r-boat"])

        #expect(coordinator.tab == .books)
        #expect(coordinator.books.router.sheet == .newBook(["r-boat"]))
    }

    @Test func recordingsAreWrittenIntoABookOnTheBooksTab() {
        let coordinator = makeCoordinator()

        coordinator.add(["r-boat"], to: "b-harbour")

        #expect(coordinator.tab == .books)
        #expect(coordinator.books.router.cover == .writing(.add(["r-boat"], to: "b-harbour")))
    }

    @Test func recordingStartsOnTheRecordingsTab() {
        let coordinator = makeCoordinator()
        coordinator.tab = .books

        coordinator.record()

        #expect(coordinator.tab == .recordings)
        #expect(coordinator.recordings.router.cover == .recorder)
    }

    @Test func aStoryThatPlaysStopsBeforeANewOneIsRecorded() throws {
        let player = PlayedVoicePlayer()
        let coordinator = makeCoordinator(player: player)
        player.play("r-boat", from: .temporaryDirectory, start: 0, end: nil)

        coordinator.record()

        #expect(player.playing == nil)
    }

    /// What the app builds at launch, played, with the same settings each time.
    private func makeCoordinator(player: PlayedVoicePlayer = PlayedVoicePlayer()) -> AppCoordinator {
        let recordings = InMemoryRecordingRepository(SampleStories.recordings)
        return AppCoordinator(container: AppContainer(
            recordings: RecordingStore(repository: recordings, process: ProcessRecordingUseCase(
                repository: recordings, transcriber: PlayedTranscriber(), digester: PlayedDigester()
            )),
            books: BookStore(repository: InMemoryBookRepository([SampleStories.book])),
            recorder: PlayedVoiceRecorder(), player: player,
            write: WriteBookUseCase(assistant: SampleStories.assistant(pace: .zero)),
            aiConnect: AIConnectAssistant(siteKey: nil),
            speech: SpeechSetup(models: PlayedSpeechModels(step: .zero), defaults: defaults)
        ), defaults: defaults)
    }
}
