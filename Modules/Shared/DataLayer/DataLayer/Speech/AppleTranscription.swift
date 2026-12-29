import AVFoundation
import CoreMedia
import Domain
import Speech

/// Transcribes on the device with Apple's speech model. The sound never leaves it.
///
/// Apple's dictation model covers more languages, but it returns a whole recording as one line without punctuation, and
/// then no passage could be traced to the moment it was told.
struct AppleTranscription: Transcriber {
    func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        guard let locale = await Self.locale(for: language) else { throw DomainError.languageNotSupported }
        try await Self.install(Self.module(locale), onProgress: onProgress)
    }

    func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        guard let locale = await Self.locale(for: language) else { throw DomainError.languageNotSupported }
        let module = Self.module(locale)
        let analyzer = SpeechAnalyzer(modules: [module])
        async let lines = Self.lines(module.results)
        do {
            if let last = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: audio)) {
                try await analyzer.finalizeAndFinish(through: last)
            } else {
                await analyzer.cancelAndFinishNow()
            }
        } catch {
            // Ends the results, which `lines` would otherwise wait for.
            await analyzer.cancelAndFinishNow()
            throw error
        }
        let transcript = try await lines
        try Task.checkCancellation()
        return transcript
    }

    /// The model's own locale for a language, or nil where it can't write it. Some devices don't have the model.
    static func locale(for language: String) async -> Locale? {
        guard SpeechTranscriber.isAvailable else { return nil }
        return await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: language))
    }

    static func locales() async -> [Locale] {
        SpeechTranscriber.isAvailable ? await SpeechTranscriber.supportedLocales : []
    }

    static func isInstalled(_ locale: Locale) async -> Bool {
        await SpeechTranscriber.installedLocales.contains { $0.identifier(.bcp47) == locale.identifier(.bcp47) }
    }

    private static func module(_ locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(locale: locale, preset: .transcription)
    }

    private static func install(
        _ module: SpeechTranscriber, onProgress: @escaping @Sendable (Double) -> Void
    ) async throws {
        do {
            guard let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) else { return }
            let observation = request.progress.observe(\.fractionCompleted) { progress, _ in
                onProgress(progress.fractionCompleted)
            }
            defer { observation.invalidate() }
            try await request.downloadAndInstall()
            onProgress(1)
        } catch let error as CancellationError {
            throw error
        } catch {
            // The system's own message doesn't tell a reader to go online.
            throw DomainError(error, otherwise: .speechModelMissing)
        }
    }

    private static func lines(
        _ results: some AsyncSequence<SpeechTranscriber.Result, any Error>
    ) async throws -> [TranscriptLine] {
        var lines: [TranscriptLine] = []
        for try await result in results {
            let words = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            if !words.isEmpty {
                let range = result.range
                lines.append(TranscriptLine(start: range.start.seconds, end: range.end.seconds, text: words))
            }
        }
        return lines
    }
}
