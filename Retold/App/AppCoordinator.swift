import AIConnect
import BooksFeature
import Domain
import Observation
import OnboardingFeature
import RecordingsFeature
import SwiftUI

/// Moves between the features, which do not know each other.
@Observable
final class AppCoordinator {
    enum Tab { case recordings, books }

    var tab = Tab.recordings
    @ObservationIgnored private let container: AppContainer

    @ObservationIgnored private(set) lazy var recordings = RecordingsCoordinator(
        dependencies: .init(
            recordings: container.recordings, books: container.books, recorder: container.recorder,
            player: container.player, speech: container.speech
        ),
        outputs: .init(
            onMakeBook: { [weak self] in self?.makeBook(from: $0) },
            onAddToBook: { [weak self] in self?.add($0, to: $1) }
        )
    )

    @ObservationIgnored private(set) lazy var books = BooksCoordinator(dependencies: .init(
        books: container.books, recordings: container.recordings, player: container.player, write: container.write,
        connectAI: { [assistant = container.aiConnect] onDone in
            AnyView(ConnectAIView(assistant: assistant, onDone: onDone))
        },
        chat: { [assistant = container.aiConnect] setup, onTool in
            AnyView(ChatView(assistant: assistant, setup: setup, onTool: onTool))
        }
    ))

    private static let onboardingKey = "hasSeenOnboarding"
    /// The introduction, until it has been seen once.
    private(set) var onboarding: OnboardingCoordinator?

    init(container: AppContainer, defaults: UserDefaults = .standard) {
        self.container = container
        guard Self.showsOnboarding(defaults) else { return }
        let assistant = container.aiConnect
        onboarding = OnboardingCoordinator(
            speech: container.speech, isAIConnected: { assistant.connection.canAnswer },
            // "Connect your AI" loads the same page again if this fails, and says what went wrong.
            findAI: { try? await assistant.start() },
            connectAI: { AnyView(ConnectAIView(assistant: assistant, onDone: $0)) },
            onDone: { [weak self] in
                defaults.set(true, forKey: Self.onboardingKey)
                self?.onboarding = nil
            }
        )
    }

    /// Sample launches go straight to the app, unless `-onboarding` asks for the introduction.
    private static func showsOnboarding(_ defaults: UserDefaults) -> Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-onboarding") { return true }
        if arguments.contains("-mock") { return false }
        #endif
        return !defaults.bool(forKey: onboardingKey)
    }

    func makeBook(from recordings: [Recording.ID]) {
        tab = .books
        books.makeBook(from: recordings)
    }

    func add(_ recordings: [Recording.ID], to book: Book.ID) {
        tab = .books
        books.add(recordings, to: book)
    }

    func record() {
        tab = .recordings
        recordings.record()
    }
}
