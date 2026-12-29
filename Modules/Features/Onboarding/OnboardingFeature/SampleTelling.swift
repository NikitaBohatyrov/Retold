import Foundation

/// The story the introduction tells, as it was said and as a book could tell it.
enum SampleTelling: String, CaseIterable, Identifiable {
    case faithful, dramatic, playful

    var id: Self { self }

    static let chapter = String(localized: "A hundred and twelve steps")
    static let spoken = String(localized: """
        So my grandfather, he kept the light at Carrow Point. And there were, what, a hundred and twelve steps. He \
        made us count them out loud.
        """)

    var name: String {
        switch self {
        case .faithful: String(localized: "As I told it")
        case .dramatic: String(localized: "Dramatic")
        case .playful: String(localized: "Playful")
        }
    }

    var text: String {
        switch self {
        case .faithful: String(localized: """
            My grandfather kept the light at Carrow Point. There were a hundred and twelve steps, and he made us count \
            them out loud.
            """)
        case .dramatic: String(localized: """
            A hundred and twelve steps rose into the dark at Carrow Point. We counted every one aloud. That was my \
            grandfather's rule, and he kept the light.
            """)
        case .playful: String(localized: """
            My grandfather kept the light at Carrow Point, and he kept us honest too: a hundred and twelve steps, \
            counted out loud, no skipping.
            """)
        }
    }
}
