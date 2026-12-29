import Foundation

/// A book made from recordings. Several books can draw on the same recording, each in its own tone.
public struct Book: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var author: String
    public var tone: Tone
    public var cover: CoverStyle
    public var createdAt: Date
    public var recordingIDs: [Recording.ID]
    /// What the person asked of every later writing, such as a name that must never be printed.
    public var rules: [String]
    /// What the person had taken out again of recordings whose rest can still be added.
    public var leftOut: [Passage.Source]
    public var acts: [Act]

    public init(
        id: String = ShortID.make("b"), title: String, author: String = "", tone: Tone = .warm,
        cover: CoverStyle = .oxblood, createdAt: Date = .now, recordingIDs: [Recording.ID] = [], rules: [String] = [],
        leftOut: [Passage.Source] = [], acts: [Act] = []
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.tone = tone
        self.cover = cover
        // To the second, as the manuscript writes it, so that a book is the same after it was read back.
        self.createdAt = Date(timeIntervalSince1970: createdAt.timeIntervalSince1970.rounded(.down))
        self.recordingIDs = recordingIDs
        self.rules = rules
        self.leftOut = leftOut
        self.acts = acts
    }

    public var passages: [Passage] { acts.flatMap(\.passages) }
    /// Every recording this book tells from. One that was worked in only halfway is not in `recordingIDs` yet, so that
    /// the rest of it can still be added.
    public var usedRecordingIDs: Set<Recording.ID> {
        Set(recordingIDs).union(passages.flatMap(\.sources).map(\.recordingID))
    }
    public var isEmpty: Bool { acts.allSatisfy(\.passages.isEmpty) }

    public func location(of passageID: Passage.ID) -> (act: Int, passage: Int)? {
        for (actIndex, act) in acts.enumerated() {
            if let index = act.passages.firstIndex(where: { $0.id == passageID }) {
                return (actIndex, index)
            }
        }
        return nil
    }
}
