import Foundation

/// A stretch of speech with the seconds it starts and ends at in its recording.
nonisolated struct TranscriptLine: Codable, Hashable, Sendable {
    var start: Double
    var end: Double
    var text: String
}
