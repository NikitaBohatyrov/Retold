import Foundation
import Testing
@testable import DataLayer

struct TranscriptionTests {
    @Test func whisperTakesALanguageFromAnyRegion() {
        #expect(WhisperTranscription.code(of: "ru-RU") == "ru")
        #expect(WhisperTranscription.code(of: "uk") == "uk")
        #expect(WhisperTranscription.code(of: "tlh") == nil)
    }

    @Test func soundsThatAreNotWordsAreLeftOut() {
        let lines = WhisperTranscription.lines([
            (4, 6, " Каждый август она ждала."), (0, 2, "[музыка]"), (2, 4, " (смех) Моя бабушка держала пчёл."), (6, 7, " ..."),
        ])

        #expect(lines.map(\.text) == ["Моя бабушка держала пчёл.", "Каждый август она ждала."])
        #expect(lines.map(\.start) == [2, 4])
    }

    @Test func whisperAddsOnlyLanguagesAppleHasNothingFor() {
        let languages = DeviceTranscription.languages(
            apple: [Locale(identifier: "en_GB"), Locale(identifier: "en_US")], whisper: ["en", "ru", "uk"]
        )

        #expect(languages == ["en-GB", "en-US", "ru", "uk"])
    }

    @Test func aModelWhoseDownloadWasCutShortIsNotReady() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let model = WhisperModel(root: root, variant: "small")
        try FileManager.default.createDirectory(
            at: root.appending(path: "models/argmaxinc/whisperkit-coreml/small"), withIntermediateDirectories: true
        )

        #expect(await !model.isReady)
    }
}
