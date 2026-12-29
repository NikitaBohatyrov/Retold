import Domain
import Observation
import RecordingsFeature

/// Moves between the features, which do not know each other.
@Observable
final class AppCoordinator {
    @ObservationIgnored private let container: AppContainer
    @ObservationIgnored private(set) lazy var recordings = RecordingsCoordinator(
        dependencies: .init(
            recordings: container.recordings, books: container.books, recorder: container.recorder,
            player: container.player, languages: container.languages
        ),
        outputs: .init(onMakeBook: { _ in }, onAddToBook: { _, _ in })
    )

    init(container: AppContainer) {
        self.container = container
    }
}
