import AVFoundation
import CoreMedia
import Domain
import Speech

/// Transcribes on the device with Apple's speech models. The sound never leaves it.
public struct SpeechTranscription: Transcriber {
    public init() {}

    public func transcribe(_ audio: URL, language: String) async throws -> [TranscriptLine] {
        let locale = Locale(identifier: language)
        if SpeechTranscriber.isAvailable,
           let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
            let module = SpeechTranscriber(locale: supported, preset: .transcription)
            async let lines = Self.lines(module.results.map { ($0.range, $0.text) })
            try await Self.analyze(audio, with: module)
            return try await lines
        }
        // The dictation models are less exact and cover more languages.
        guard let supported = await DictationTranscriber.supportedLocale(equivalentTo: locale) else {
            throw DomainError.languageNotSupported
        }
        let module = DictationTranscriber(locale: supported, preset: .longDictation)
        async let lines = Self.lines(module.results.map { ($0.range, $0.text) })
        try await Self.analyze(audio, with: module)
        return try await lines
    }

    /// The languages either model can write, for the recorder's menu.
    public static func languages() async -> [String] {
        let all = await SpeechTranscriber.supportedLocales + DictationTranscriber.supportedLocales
        return Set(all.map { $0.identifier(.bcp47) }).sorted()
    }

    private static func analyze(_ audio: URL, with module: any SpeechModule) async throws {
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
            try await request.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [module])
        if let last = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: audio)) {
            try await analyzer.finalizeAndFinish(through: last)
        } else {
            await analyzer.cancelAndFinishNow()
        }
    }

    private static func lines<Results: AsyncSequence>(
        _ results: Results
    ) async throws -> [TranscriptLine] where Results.Element == (CMTimeRange, AttributedString) {
        var lines: [TranscriptLine] = []
        for try await (range, text) in results {
            let words = String(text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            if !words.isEmpty {
                lines.append(TranscriptLine(start: range.start.seconds, end: range.end.seconds, text: words))
            }
        }
        return lines
    }
}
