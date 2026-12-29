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
            onMakeBook: { [weak self] recordings in
                self?.tab = .books
                self?.books.makeBook(from: recordings)
            },
            onAddToBook: { [weak self] recordings, book in
                self?.tab = .books
                self?.books.add(recordings, to: book)
            }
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

    func record() {
        tab = .recordings
        recordings.record()
    }
}
