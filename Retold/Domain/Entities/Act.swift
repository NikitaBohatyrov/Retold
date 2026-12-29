import Foundation

/// A chapter of a life.
nonisolated struct Act: Identifiable, Hashable, Sendable {
    var id = ShortID.make("a")
    var title: String
    var passages: [Passage] = []
}
