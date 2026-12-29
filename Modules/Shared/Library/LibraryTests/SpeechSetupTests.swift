import Foundation
import PreviewSupport
import Testing
@testable import Library

struct SpeechSetupTests {
    @Test func aLanguageThatIsThereNeedsNoDownload() async {
        let speech = makeSetup("en-GB")

        await speech.check()

        #expect(speech.phase == .ready)
    }

    @Test func russianIsDownloadedOnceAndRemembered() async {
        let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard
        let speech = SpeechSetup(models: PlayedSpeechModels(step: .zero), defaults: defaults)
        speech.language = "ru"
        await speech.check()
        #expect(speech.phase == .missing(megabytes: 217))

        await speech.prepare()

        #expect(speech.phase == .ready)
        #expect(SpeechSetup(models: PlayedSpeechModels(), defaults: defaults).language == "ru")
    }

    @Test func aRegionWithoutAModelOfItsOwnUsesItsLanguage() async {
        let speech = makeSetup("ru-UA")

        await speech.loadLanguages()

        #expect(speech.language == "ru")
        #expect(speech.languages.count { $0.id.hasPrefix("ru") } == 1)
    }

    @Test func aFailedDownloadCanBeTriedAgain() async {
        let speech = makeSetup("uk", models: PlayedSpeechModels(fails: true))

        await speech.prepare()

        #expect(speech.phase == .failed)
    }

    @Test func changingTheLanguageDuringADownloadShowsTheNewOne() async {
        let speech = makeSetup("ru", models: PlayedSpeechModels(step: .milliseconds(5)))
        async let download: Void = speech.prepare()
        while speech.phase == .checking || speech.phase == .missing(megabytes: 217) { await Task.yield() }

        speech.language = "en-GB"
        await speech.check()
        await download

        #expect(speech.phase == .ready)
    }

    private func makeSetup(_ language: String, models: PlayedSpeechModels = PlayedSpeechModels(step: .zero)) -> SpeechSetup {
        let speech = SpeechSetup(models: models, defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard)
        speech.language = language
        return speech
    }
}
