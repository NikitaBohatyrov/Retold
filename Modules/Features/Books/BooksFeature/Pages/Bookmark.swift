import Domain
import Observation

/// A line in a book. A passage can run over many pages, so the passage alone would not find the page again.
struct BookPlace: Codable, Equatable {
    var passage: Passage.ID
    /// Where in the passage the line starts.
    var character = 0
}

/// Where a book is open. The pages report here when they are turned by hand, and turn when they are asked to.
///
/// Laying the book out again, as when the phone is turned or unfolded, changes neither. Otherwise every turn of the
/// phone would leave the reader a little further back.
@Observable
final class Bookmark {
    /// Nil until the book has been read, which opens it at the first chapter.
    private(set) var place: BookPlace?
    /// Counts the times the pages were asked to turn. The place can be the same twice while the page is not.
    private(set) var requests = 0
    @ObservationIgnored private let onMove: (BookPlace) -> Void

    init(_ place: BookPlace? = nil, onMove: @escaping (BookPlace) -> Void = { _ in }) {
        self.place = place
        self.onMove = onMove
    }

    /// Asks the pages to turn to a passage.
    func turn(to passage: Passage.ID) {
        move(to: BookPlace(passage: passage))
        requests += 1
    }

    /// The reader turned to a page that starts here. A page without text leaves the mark where it was.
    func turned(to place: BookPlace?) {
        if let place { move(to: place) }
    }

    private func move(to place: BookPlace) {
        guard place != self.place else { return }
        self.place = place
        onMove(place)
    }
}
