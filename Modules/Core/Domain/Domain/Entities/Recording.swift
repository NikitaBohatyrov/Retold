import Foundation

/// One story as it was told. Books draw from recordings and never change them.
public struct Recording: Identifiable, Codable, Hashable, Sendable {
    public enum Stage: String, Codable, Sendable {
        /// Being told. A recording still at this stage on the next launch was cut short.
        case recording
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
    /// Why the last work on it stopped, until it is tried again.
    public var failure: DomainError?
    /// How often work on this stage was started without coming to an end. Waiting for a download doesn't count.
    public var attempts = 0

    public init(
        id: String = ShortID.make("r"), createdAt: Date = .now, duration: Double,
        language: String = Locale.current.identifier(.bcp47)
    ) {
        self.id = id
        self.createdAt = createdAt
        self.duration = duration
        self.language = language
    }

    /// Whether the app may go on with it unasked. Work that was cut off twice may be what closed the app, for example
    /// by using up the memory, and work that failed for good would only fail again.
    public var goesOnByItself: Bool {
        (stage == .recorded || stage == .transcribed) && attempts < 2 && failure?.isPassing ?? true
    }

    /// The words told between two moments, which a passage keeps as its source of facts.
    public func words(from start: Double, to end: Double) -> String {
        transcript.filter { $0.end > start && $0.start < end }.map(\.text).joined(separator: " ")
    }
}

extension Recording {
    /// Recordings kept by an earlier version lack the newer keys, and have to be read all the same.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        createdAt = try values.decode(Date.self, forKey: .createdAt)
        duration = try values.decode(Double.self, forKey: .duration)
        language = try values.decode(String.self, forKey: .language)
        stage = try values.decode(Stage.self, forKey: .stage)
        transcript = try values.decode([TranscriptLine].self, forKey: .transcript)
        digest = try values.decodeIfPresent(RecordingDigest.self, forKey: .digest)
        failure = try? values.decodeIfPresent(DomainError.self, forKey: .failure)
        attempts = try values.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
    }
}
