import Foundation

/// One story as it was told. Books draw from recordings and never change them.
nonisolated struct Recording: Identifiable, Codable, Hashable, Sendable {
    enum Stage: String, Codable, Sendable {
        case recorded, transcribed, ready
    }

    let id: String
    var createdAt: Date
    var duration: Double
    /// The language it was told in, as a BCP 47 identifier.
    var language: String
    var stage: Stage = .recorded
    var transcript: [TranscriptLine] = []
    var digest: RecordingDigest?

    init(
        id: String = ShortID.make("r"), createdAt: Date = .now, duration: Double,
        language: String = Locale.current.identifier(.bcp47)
    ) {
        self.id = id
        self.createdAt = createdAt
        self.duration = duration
        self.language = language
    }

    /// The words told between two moments, which a passage keeps as its source of facts.
    func words(from start: Double, to end: Double) -> String {
        transcript.filter { $0.end > start && $0.start < end }.map(\.text).joined(separator: " ")
    }
}
