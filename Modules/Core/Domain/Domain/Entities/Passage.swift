import Foundation

/// A paragraph or a few of a book, linked to the moments it was told.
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
    /// Every telling its facts come from, the first one first. A later recording can add to a passage.
    public var sources: [Source]
    /// When the story happened, in the teller's own precision: `2003`, `2003-07` or `2003-summer`.
    public var when: String?
    public var text: String
    /// Whether the person had it written or changed in the chat. Its text then says things its recordings do not, or
    /// leaves out what they do say, and a retelling has to keep to that.
    public var isFromChat: Bool

    public init(
        id: String = ShortID.make("p"), source: Source? = nil, when: String? = nil, text: String,
        isFromChat: Bool = false
    ) {
        self.id = id
        sources = source.map { [$0] } ?? []
        self.when = when
        self.text = text
        self.isFromChat = isFromChat
    }

    /// The telling the passage began with, which is the one the reader hears.
    public var source: Source? { sources.first }
}
