import Foundation

/// A stretch of speech with the seconds it starts and ends at in its recording.
public struct TranscriptLine: Codable, Hashable, Sendable {
    public var start: Double
    public var end: Double
    public var text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}
