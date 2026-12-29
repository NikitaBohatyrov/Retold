import Foundation

/// One story as it was told. Books draw from recordings and never change them.
public struct Recording: Identifiable, Codable, Hashable, Sendable {
    public enum Stage: String, Codable, Sendable {
        case recorded, transcribed, ready
    }

    public let id: String
    public var createdAt: Date
    public var duration: Double
    /// The language it was told in, as a BCP 47 identifier.
    public var language: String
    public var stage: Stage = .recorded
    public var transcript: [TranscriptLine] = []
    public var digest: RecordingDigest?

    public init(
        id: String = ShortID.make("r"), createdAt: Date = .now, duration: Double,
        language: String = Locale.current.identifier(.bcp47)
    ) {
        self.id = id
        self.createdAt = createdAt
        self.duration = duration
        self.language = language
    }

    /// The words told between two moments, which a passage keeps as its source of facts.
    public func words(from start: Double, to end: Double) -> String {
        transcript.filter { $0.end > start && $0.start < end }.map(\.text).joined(separator: " ")
    }
}
