import Domain
import Foundation

/// Writes a story down on the device: with Apple's model in the languages it covers, and with Whisper in the others.
public struct DeviceTranscription: Transcriber, SpeechModels {
    private let whisper: WhisperModel

    public init(whisper: WhisperModel = WhisperModel()) {
        self.whisper = whisper
    }

    /// Runs apart from its caller, which is a store on the main actor.
    @concurrent
    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        try await engine(for: language).transcribe(audio, language: language)
    }

    @concurrent
    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        try await engine(for: language).prepare(language, onProgress: onProgress)
    }

    public func languages() async -> [String] {
        Self.languages(apple: await AppleTranscription.locales(), whisper: WhisperTranscription.languages)
    }

    public func state(for language: String) async -> SpeechModelState {
        if let locale = await AppleTranscription.locale(for: language) {
            return await AppleTranscription.isInstalled(locale) ? .ready : .system
        }
        guard WhisperTranscription.code(of: language) != nil else { return .unsupported }
        return await whisper.isReady ? .ready : .download(megabytes: WhisperModel.megabytes)
    }

    private func engine(for language: String) async -> any Transcriber {
        await AppleTranscription.locale(for: language) == nil
            ? WhisperTranscription(model: whisper) : AppleTranscription()
    }

    /// Whisper adds only the languages Apple has nothing for. Both are compared by Whisper's codes, since the same
    /// language can have two tags.
    static func languages(apple: [Locale], whisper: Set<String>) -> [String] {
        let covered = Set(apple.compactMap { WhisperTranscription.code(of: $0.identifier(.bcp47)) })
        let added = whisper.filter { WhisperTranscription.code(of: $0).map(covered.contains) == false }
        return Set(apple.map { $0.identifier(.bcp47) }).union(added).sorted()
    }
}
