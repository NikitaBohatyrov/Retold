import Domain
import Foundation
import WhisperKit

/// Transcribes on the device with OpenAI's Whisper, for the languages Apple's speech model doesn't cover. The sound
/// never leaves the device; only the model is downloaded, once.
public struct WhisperTranscription: Transcriber {
    private let model: WhisperModel

    public init(model: WhisperModel) {
        self.model = model
    }

    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        guard let code = Self.code(of: language) else { throw DomainError.languageNotSupported }
        let whisper = try await model.load(from: model.folder())
        let options = DecodingOptions(language: code, skipSpecialTokens: true, chunkingStrategy: .vad)
        let results = try await whisper.transcribe(audioPath: audio.path(percentEncoded: false), decodeOptions: options)
        return Self.lines(results.flatMap(\.segments).map { ($0.start, $0.end, $0.text) })
    }

    static let languages = Set(Constants.languages.values)

    /// Whisper's own code for a language, such as "ru" for "ru-RU".
    static func code(of language: String) -> String? {
        let code = Locale(identifier: language).language.languageCode?.identifier(.alpha2)
        return code.flatMap { languages.contains($0) ? $0 : nil }
    }

    /// Whisper describes silence and music in brackets. Those are not the teller's words.
    static func lines(_ segments: [(start: Float, end: Float, text: String)]) -> [TranscriptLine] {
        segments.compactMap { segment in
            let text = segment.text.replacing(/\[[^\]]*\]|\([^)]*\)|\*[^*]*\*/, with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.contains(where: \.isLetter) else { return nil }
            return TranscriptLine(start: Double(segment.start), end: Double(segment.end), text: text)
        }
        .sorted { $0.start < $1.start }
    }
}
