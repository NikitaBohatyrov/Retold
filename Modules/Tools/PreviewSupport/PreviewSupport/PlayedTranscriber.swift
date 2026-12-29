import Domain
import Foundation

#if DEBUG
/// Hears the same words in every recording, or nothing at all.
public struct PlayedTranscriber: Transcriber {
    private let lines: [TranscriptLine]

    public init(_ lines: [TranscriptLine] = [TranscriptLine(start: 0, end: 4, text: "We lived by the sea.")]) {
        self.lines = lines
    }

    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        lines
    }
}
#endif
