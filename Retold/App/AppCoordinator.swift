import AIConnect
import BooksFeature
import Domain
import Observation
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
            player: container.player, languages: container.languages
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
        }
    ))

    init(container: AppContainer) {
        self.container = container
    }

    func record() {
        tab = .recordings
        recordings.record()
    }
}
