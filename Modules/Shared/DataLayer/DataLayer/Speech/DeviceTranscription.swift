import Domain
import Foundation
import WhisperKit

/// Writes a story down on the device with OpenAI's Whisper. The sound never leaves it; only the model is downloaded,
/// once for all languages.
public struct DeviceTranscription: Transcriber, SpeechModels {
    private let model: WhisperModel

    public init(model: WhisperModel = WhisperModel()) {
        self.model = model
    }

    public func languages() async -> [String] { WhisperLanguage.tags }

    public func state(for language: String) async -> SpeechModelState {
        guard WhisperLanguage.code(of: language) != nil else { return .unsupported }
        return await model.isReady ? .ready : .download(megabytes: WhisperModel.megabytes)
    }

    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        // The model is no use to a language it doesn't know, so that is found out before the download.
        guard WhisperLanguage.code(of: language) != nil else { throw DomainError.languageNotSupported }
        _ = try await model.folder(onProgress: onProgress)
    }

    /// Runs apart from its caller, which is a store on the main actor.
    @concurrent
    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        guard let code = WhisperLanguage.code(of: language) else { throw DomainError.languageNotSupported }
        let whisper = try await model.load(from: model.folder())
        // Reads the sound piece by piece, since a whole story takes 230 MB per hour. It also throws when one piece
        // fails, where reading the whole file at once leaves that piece out and says nothing.
        let results = try await whisper.transcribe(
            audioPath: audio.path(percentEncoded: false),
            audioInputOptions: AudioInputOptions(audioLoadingMode: .incremental),
            decodeOptions: DecodingOptions(language: code, skipSpecialTokens: true, chunkingStrategy: .vad)
        )
        // Cancelled, it returns the pieces it had.
        try Task.checkCancellation()
        return Self.lines(results.flatMap(\.segments).map {
            TranscriptLine(start: Double($0.start), end: Double($0.end), text: $0.text)
        })
    }

    /// Whisper describes silence and music in brackets. Those are not the teller's words.
    static func lines(_ segments: [TranscriptLine]) -> [TranscriptLine] {
        segments.compactMap { segment in
            let text = segment.text.replacing(/\[[^\]]*\]|\([^)]*\)|\*[^*]*\*/, with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.contains(where: \.isLetter) else { return nil }
            return TranscriptLine(start: segment.start, end: segment.end, text: text)
        }
        .sorted { $0.start < $1.start }
    }
}
