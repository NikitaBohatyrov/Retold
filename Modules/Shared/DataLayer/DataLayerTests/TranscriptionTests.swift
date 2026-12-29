import Domain
import Foundation
import Testing
@testable import DataLayer

struct TranscriptionTests {
    @Test func whisperTakesALanguageFromAnyRegion() {
        #expect(WhisperTranscription.code(of: "ru-RU") == "ru")
        #expect(WhisperTranscription.code(of: "uk") == "uk")
        #expect(WhisperTranscription.code(of: "tlh") == nil)
    }

    @Test(arguments: WhisperTranscription.languages)
    func whisperTakesEveryLanguageItOffers(language: String) {
        #expect(WhisperTranscription.code(of: language) != nil)
    }

    @Test(arguments: [("nb-NO", "no"), ("fil-PH", "tl"), ("jv", "jw")])
    func whisperKnowsSomeLanguagesByAnOlderCode(language: String, code: String) {
        #expect(WhisperTranscription.code(of: language) == code)
        #expect(WhisperTranscription.languages.contains(WhisperTranscription.tag(of: code)))
    }

    /// Only the large Whisper model knows Cantonese. The others would write it down as English.
    @Test func whisperDoesNotOfferCantonese() {
        #expect(WhisperTranscription.code(of: "yue") == nil)
    }

    @Test(arguments: ["ga-IE", "zu"])
    func aLanguageNothingUnderstandsIsRefusedBeforeADownload(language: String) async throws {
        let model = WhisperModel(root: .temporaryDirectory.appending(path: UUID().uuidString), variant: "small") { _ in
            Issue.record("Downloaded a model that can't help")
        }
        let speech = DeviceTranscription(whisper: model)

        #expect(await speech.state(for: language) == .unsupported)
        await #expect(throws: DomainError.languageNotSupported) { try await speech.prepare(language) { _ in } }
    }

    @Test func soundsThatAreNotWordsAreLeftOut() {
        let lines = WhisperTranscription.lines([
            TranscriptLine(start: 4, end: 6, text: " Каждый август она ждала."),
            TranscriptLine(start: 0, end: 2, text: "[музыка]"),
            TranscriptLine(start: 2, end: 4, text: " (смех) Моя бабушка держала пчёл."),
            TranscriptLine(start: 6, end: 7, text: " ..."),
        ])

        #expect(lines.map(\.text) == ["Моя бабушка держала пчёл.", "Каждый август она ждала."])
        #expect(lines.map(\.start) == [2, 4])
    }

    @Test func whisperAddsOnlyLanguagesAppleHasNothingFor() {
        let languages = DeviceTranscription.languages(
            apple: [Locale(identifier: "en_GB"), Locale(identifier: "en_US")], whisper: ["en", "ru", "uk"]
        )

        #expect(languages == ["en-GB", "en-US", "ru", "uk"])
        #expect(DeviceTranscription.languages(apple: [Locale(identifier: "nb_NO")], whisper: ["nb"]) == ["nb-NO"])
    }
}
