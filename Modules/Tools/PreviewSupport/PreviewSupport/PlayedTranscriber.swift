import Domain
import Foundation

#if DEBUG
/// Hears the same words in every recording, or nothing at all. It can fail first, and be held at a gate.
public actor PlayedTranscriber: Transcriber {
    /// Plays the download of a speech model.
    public typealias Download = @Sendable (_ onProgress: @Sendable (Double) -> Void) async throws -> Void

    /// The sounds it was asked to write down, oldest first.
    public private(set) var heard: [URL] = []
    private let lines: [TranscriptLine]
    private var failures: [any Error]
    private let gate: PlayedGate?
    private let download: Download?

    public init(
        _ lines: [TranscriptLine] = [TranscriptLine(start: 0, end: 4, text: "We lived by the sea.")],
        failures: [any Error] = [], gate: PlayedGate? = nil, download: Download? = nil
    ) {
        self.lines = lines
        self.failures = failures
        self.gate = gate
        self.download = download
    }

    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        if let download { try await download(onProgress) }
    }

    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        heard.append(audio)
        await gate?.pass()
        if !failures.isEmpty { throw failures.removeFirst() }
        return lines
    }
}
#endif
