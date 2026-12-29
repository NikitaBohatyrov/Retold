import Foundation

/// A paragraph or a few of a book, linked to the moment it was told.
public struct Passage: Identifiable, Hashable, Sendable {
    public struct Source: Hashable, Sendable {
        public var recordingID: Recording.ID
        public var start: Double
        public var end: Double

        public init(recordingID: Recording.ID, start: Double, end: Double) {
            self.recordingID = recordingID
            self.start = start
            self.end = end
        }
    }

    public var id: String
    public var source: Source?
    /// When the story happened, in the teller's own precision: `2003`, `2003-07` or `2003-summer`.
    public var when: String?
    public var text: String

    public init(id: String = ShortID.make("p"), source: Source? = nil, when: String? = nil, text: String) {
        self.id = id
        self.source = source
        self.when = when
        self.text = text
    }
}
