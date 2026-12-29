import Foundation

/// How a book tells its stories. A tone changes the telling and never the facts.
public enum Tone: String, CaseIterable, Codable, Identifiable, Sendable {
    case faithful, warm, direct, dramatic, playful

    public var id: Self { self }

    /// What the AI is told about the tone.
    public var guidance: String {
        switch self {
        case .faithful: "Stay close to the teller's own words. Only tidy grammar, repetition and filler."
        case .warm: "Warm and intimate, as if told to family at a kitchen table."
        case .direct: "Plain and direct. Short sentences, no ornament."
        case .dramatic: "Dramatic: strong openings, tension and vivid pacing."
        case .playful: "Light and funny, with affection for everyone in the story."
        }
    }
}
