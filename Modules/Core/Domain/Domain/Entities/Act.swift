import Foundation

/// A chapter of a life.
public struct Act: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var passages: [Passage]

    public init(id: String = ShortID.make("a"), title: String, passages: [Passage] = []) {
        self.id = id
        self.title = title
        self.passages = passages
    }
}
