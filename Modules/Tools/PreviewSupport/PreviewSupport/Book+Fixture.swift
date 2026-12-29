import Domain
import Foundation

#if DEBUG
extension Book {
    /// Two acts and three passages with fixed ids.
    public static let fixture = Book(
        id: "b-one", title: "My Life", author: "Vera Lind", tone: .direct,
        createdAt: Date(timeIntervalSince1970: 1_790_000_000), recordingIDs: ["r-one"],
        acts: [
            Act(id: "a-one", title: "The workshop", passages: [
                Passage(
                    id: "p-one", source: .init(recordingID: "r-one", start: 252, end: 330), when: "2003-summer",
                    text: "The workshop smelled of pine.\n\nI was seven."
                ),
                Passage(id: "p-two", source: nil, when: nil, text: "He never let me use the saw."),
            ]),
            Act(id: "a-two", title: "The sea", passages: [
                Passage(id: "p-three", source: nil, when: "2010", text: "We moved to the coast."),
            ]),
        ]
    )
}
#endif
