import Domain
import Foundation
import Testing
@testable import DataLayer

struct TranscriptionTests {
    /// Recordings made before keep the tag of a region, which Whisper has no use for.
    @Test(arguments: [
        ("en-US", "en"), ("en-GB", "en"), ("pt-BR", "pt"), ("zh-Hant-TW", "zh"), ("ru-RU", "ru"), ("uk", "uk"),
        ("nb-NO", "no"), ("fil-PH", "tl"), ("jv", "jw"),
    ])
    func whisperTakesALanguageFromAnyRegion(language: String, code: String) {
        #expect(WhisperLanguage.code(of: language) == code)
    }

    @Test(arguments: WhisperLanguage.tags)
    func whisperTakesEveryLanguageItOffers(language: String) {
        #expect(WhisperLanguage.code(of: language) != nil)
    }

    @Test func noLanguageIsOfferedTwice() {
        let names = WhisperLanguage.tags.compactMap { Locale(identifier: "en").localizedString(forIdentifier: $0) }
        #expect(names.count == WhisperLanguage.tags.count)
        #expect(Set(names).count == names.count)
    }

    /// Only the large Whisper model knows Cantonese. The others would write it down as English.
    @Test(arguments: ["yue", "ga-IE", "zu"])
    func aLanguageWhisperDoesNotKnowIsRefusedBeforeADownload(language: String) async throws {
        let model = WhisperModel(root: .temporaryDirectory.appending(path: UUID().uuidString), variant: "small") { _ in
            Issue.record("Downloaded a model that can't help")
        }
        let speech = DeviceTranscription(model: model)

        #expect(await speech.state(for: language) == .unsupported)
        await #expect(throws: DomainError.languageNotSupported) { try await speech.prepare(language) { _ in } }
    }

    @Test func soundsThatAreNotWordsAreLeftOut() {
        let lines = DeviceTranscription.lines([
            TranscriptLine(start: 4, end: 6, text: " Каждый август она ждала."),
            TranscriptLine(start: 0, end: 2, text: "[музыка]"),
            TranscriptLine(start: 2, end: 4, text: " (смех) Моя бабушка держала пчёл."),
            TranscriptLine(start: 6, end: 7, text: " ..."),
        ])

        #expect(lines.map(\.text) == ["Моя бабушка держала пчёл.", "Каждый август она ждала."])
        #expect(lines.map(\.start) == [2, 4])
    }
}
