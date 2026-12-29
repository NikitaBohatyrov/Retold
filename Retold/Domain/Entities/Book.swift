import Foundation

/// A book made from recordings. Several books can draw on the same recording, each in its own tone.
nonisolated struct Book: Identifiable, Hashable, Sendable {
    var id = ShortID.make("b")
    var title: String
    var author = ""
    var tone = Tone.warm
    var cover = CoverStyle.terracotta
    var createdAt = Date.now
    var recordingIDs: [Recording.ID] = []
    var acts: [Act] = []

    var passages: [Passage] { acts.flatMap(\.passages) }
    var isEmpty: Bool { acts.allSatisfy(\.passages.isEmpty) }

    func location(of passageID: Passage.ID) -> (act: Int, passage: Int)? {
        for (actIndex, act) in acts.enumerated() {
            if let index = act.passages.firstIndex(where: { $0.id == passageID }) {
                return (actIndex, index)
            }
        }
        return nil
    }
}
