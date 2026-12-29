import Foundation

/// Writes down what a recording says, with the time of each stretch of speech.
public protocol Transcriber: Sendable {
    func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine]
}
