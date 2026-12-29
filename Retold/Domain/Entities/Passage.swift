import Foundation

/// A paragraph or a few of a book, linked to the moment it was told.
nonisolated struct Passage: Identifiable, Hashable, Sendable {
    struct Source: Hashable, Sendable {
        var recordingID: Recording.ID
        var start: Double
        var end: Double
    }

    var id = ShortID.make("p")
    var source: Source?
    /// When the story happened, in the teller's own precision: `2003`, `2003-07` or `2003-summer`.
    var when: String?
    var text: String
}
