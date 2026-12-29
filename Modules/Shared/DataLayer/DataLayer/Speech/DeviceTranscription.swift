import Domain
import Foundation

/// Writes a story down on the device: with Apple's model in the languages it covers, and with Whisper in the others.
public struct DeviceTranscription: Transcriber, SpeechModels {
    private let whisper: WhisperModel

    public init(whisper: WhisperModel = WhisperModel()) {
        self.whisper = whisper
    }

    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        if await AppleTranscription.locale(for: language) != nil {
            return try await AppleTranscription().transcribe(audio, language: language)
        }
        return try await WhisperTranscription(model: whisper).transcribe(audio, language: language)
    }

    public func languages() async -> [String] {
        Self.languages(apple: await AppleTranscription.locales(), whisper: WhisperTranscription.languages)
    }

    public func state(for language: String) async -> SpeechModelState {
        if let locale = await AppleTranscription.locale(for: language) {
            return await AppleTranscription.isInstalled(locale) ? .ready : .system
        }
        return await whisper.isReady ? .ready : .download(megabytes: WhisperModel.megabytes)
    }

    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        if let locale = await AppleTranscription.locale(for: language) {
            try await AppleTranscription.install(locale, onProgress: onProgress)
        } else {
            _ = try await whisper.folder(onProgress: onProgress)
        }
    }

    /// Whisper adds only the languages Apple has nothing for.
    static func languages(apple: [Locale], whisper: Set<String>) -> [String] {
        let covered = Set(apple.compactMap { $0.language.languageCode?.identifier(.alpha2) })
        return Set(apple.map { $0.identifier(.bcp47) }).union(whisper.subtracting(covered)).sorted()
    }
}
