import Domain
import Library
import PreviewSupport
import SwiftUI
import Testing
@testable import BooksFeature

/// What opens after a screen is done.
struct BooksCoordinatorTests {
    @Test func aNewBookGetsItsStoriesAndThenOpens() {
        let coordinator = makeCoordinator()
        coordinator.makeBook(from: ["r-boat"])

        coordinator.saved("b-harbour", isNew: true, from: ["r-boat"])
        #expect(coordinator.router.sheet == nil)
        coordinator.showNext()
        #expect(coordinator.router.cover == .writing(.add(["r-boat"], to: "b-harbour")))

        coordinator.written("b-harbour", changed: "p-loaf")
        #expect(coordinator.router.cover == nil)
        coordinator.showNext()
        #expect(coordinator.router.cover == .reader("b-harbour"))
    }

    @Test func aNewBookWithoutStoriesOpensAtOnce() {
        let coordinator = makeCoordinator()
        coordinator.makeBook(from: [])

        coordinator.saved("b-harbour", isNew: true, from: [])
        coordinator.showNext()

        #expect(coordinator.router.cover == .reader("b-harbour"))
    }

    @Test func writingThatKeptNothingLeadsBackToTheShelf() {
        let coordinator = makeCoordinator()
        coordinator.add(["r-boat"], to: "b-harbour")

        coordinator.written("b-harbour", changed: nil)
        coordinator.showNext()

        #expect(coordinator.router.cover == nil)
    }

    @Test(arguments: [BooksRoute.talking("b-harbour"), .details("b-harbour")])
    func whatClosesOverTheOpenBookLeavesItOpen(route: BooksRoute) {
        let coordinator = makeCoordinator()
        coordinator.router.presentFullScreen(.reader("b-harbour"))
        coordinator.readerRouter.present(route)

        if case .details = route {
            coordinator.saved("b-harbour", isNew: false, from: [])
        } else {
            coordinator.written("b-harbour", changed: "p-loaf")
        }
        coordinator.showNext()

        #expect(coordinator.readerRouter.sheet == nil)
        #expect(coordinator.router.cover == .reader("b-harbour"))
    }

    private func makeCoordinator() -> BooksCoordinator {
        let recordings = InMemoryRecordingRepository(SampleStories.recordings)
        return BooksCoordinator(dependencies: .init(
            books: BookStore(repository: InMemoryBookRepository([SampleStories.book])),
            recordings: RecordingStore(repository: recordings, process: ProcessRecordingUseCase(
                repository: recordings, transcriber: PlayedTranscriber(), digester: PlayedDigester()
            )),
            player: PlayedVoicePlayer(), write: WriteBookUseCase(assistant: SampleStories.assistant(pace: .zero)),
            connectAI: { _ in AnyView(EmptyView()) }, chat: { _, _ in AnyView(EmptyView()) }
        ))
    }
}
