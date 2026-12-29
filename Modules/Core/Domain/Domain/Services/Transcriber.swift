import Foundation

/// Writes down what a recording says, with the time of each stretch of speech.
public protocol Transcriber: Sendable {
    /// Downloads the speech model and gets it ready, unless it is there. `onProgress` gets the share that is
    /// downloaded, from 0 to 1.
    func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws
    func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine]
}
