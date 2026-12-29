import Domain
import Foundation
import Observation

/// Where each book was left open.
@Observable
final class ReadingPlaces {
    private static let key = "readingPlaces"
    private var places: [Book.ID: Passage.ID]
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        places = defaults.dictionary(forKey: Self.key) as? [Book.ID: Passage.ID] ?? [:]
    }

    subscript(id: Book.ID) -> Passage.ID? {
        get { places[id] }
        set {
            guard places[id] != newValue else { return }
            places[id] = newValue
            defaults.set(places, forKey: Self.key)
        }
    }
}
