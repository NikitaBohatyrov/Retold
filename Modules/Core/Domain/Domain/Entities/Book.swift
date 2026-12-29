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
    public var acts: [Act]

    public init(
        id: String = ShortID.make("b"), title: String, author: String = "", tone: Tone = .warm,
        cover: CoverStyle = .oxblood, createdAt: Date = .now, recordingIDs: [Recording.ID] = [], acts: [Act] = []
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.tone = tone
        self.cover = cover
        // To the second, as the manuscript writes it, so that a book is the same after it was read back.
        self.createdAt = Date(timeIntervalSince1970: createdAt.timeIntervalSince1970.rounded(.down))
        self.recordingIDs = recordingIDs
        self.acts = acts
    }

    public var passages: [Passage] { acts.flatMap(\.passages) }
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
