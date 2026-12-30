import Domain
import Foundation

/// Where each book was left open.
final class ReadingPlaces {
    private static let key = "bookmarks"
    private var places: [Book.ID: BookPlace]
    private var bookmarks: [Book.ID: Bookmark] = [:]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        places = defaults.data(forKey: Self.key).flatMap {
            try? JSONDecoder().decode([Book.ID: BookPlace].self, from: $0)
        } ?? [:]
    }

    /// The one bookmark of a book, so whoever turns it turns the pages on screen.
    subscript(id: Book.ID) -> Bookmark {
        if let bookmark = bookmarks[id] { return bookmark }
        let bookmark = Bookmark(places[id]) { [weak self] in self?.keep($0, in: id) }
        bookmarks[id] = bookmark
        return bookmark
    }

    private func keep(_ place: BookPlace, in id: Book.ID) {
        places[id] = place
        defaults.set(try? JSONEncoder().encode(places), forKey: Self.key)
    }
}
