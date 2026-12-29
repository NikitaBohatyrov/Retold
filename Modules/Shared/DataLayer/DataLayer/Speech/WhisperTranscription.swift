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

    /// Whisper's model is no use to a language it doesn't know, so that is found out before the download.
    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        guard Self.code(of: language) != nil else { throw DomainError.languageNotSupported }
        _ = try await model.folder(onProgress: onProgress)
    }

    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        guard let code = Self.code(of: language) else { throw DomainError.languageNotSupported }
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

    /// Whisper's own codes, without Cantonese: only the large model knows it, and the others would write English.
    static let codes = Set(Constants.languages.values).subtracting(["yue"])
    /// Where Whisper kept a code that the rest of the world has replaced.
    private static let replaced = ["nb": "no", "fil": "tl", "jv": "jw"]

    /// The languages as BCP 47 tags, the way they are offered and kept with a recording.
    static let languages = Set(codes.map(tag))

    static func tag(of code: String) -> String {
        replaced.first { $0.value == code }?.key ?? code
    }

    /// Whisper's own code for a language, such as "ru" for "ru-RU".
    static func code(of language: String) -> String? {
        guard let tag = Locale(identifier: language).language.languageCode?.identifier(.alpha2) else { return nil }
        let code = replaced[tag] ?? tag
        return codes.contains(code) ? code : nil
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
