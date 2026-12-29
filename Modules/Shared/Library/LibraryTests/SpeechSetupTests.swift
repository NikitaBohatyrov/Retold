import Domain
import Foundation
import PreviewSupport
import Testing
@testable import Library

struct SpeechSetupTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard

    @Test func aLanguageThatIsThereNeedsNoDownload() async {
        let speech = makeSetup("en-GB")

        await speech.check()

        #expect(speech.phase == .ready)
    }

    @Test func russianIsDownloadedOnceAndRemembered() async {
        let models = PlayedSpeechModels(step: .zero)
        let speech = makeSetup("ru", models: models)
        await speech.check()
        #expect(speech.phase == .missing(megabytes: 217))

        await speech.prepare()
        await speech.prepare()

        #expect(speech.phase == .ready)
        #expect(await models.prepared == ["ru"])
        #expect(SpeechSetup(models: PlayedSpeechModels(), defaults: defaults).language == "ru")
    }

    @Test func aRegionWithoutAModelOfItsOwnUsesItsLanguage() async {
        let speech = makeSetup("ru-UA")

        await speech.loadLanguages()

        #expect(speech.language == "ru")
        #expect(speech.languages.count { $0.id.hasPrefix("ru") } == 1)
    }

    @Test func aLanguageNothingUnderstandsIsNotOffered() async {
        let models = PlayedSpeechModels(step: .zero)
        let speech = makeSetup("ga-IE", models: models)

        await speech.prepare()

        #expect(!speech.languages.map(\.id).contains("ga-IE"))
        #expect(speech.languages.map(\.id).contains(speech.language))
        #expect(await models.prepared.contains("ga-IE") == false)
    }

    @Test func aFailedDownloadCanBeTriedAgain() async {
        let speech = makeSetup(
            "uk", models: PlayedSpeechModels(step: .zero, failures: [DomainError.speechModelMissing])
        )
        await speech.prepare()
        #expect(speech.phase == .failed)

        await speech.prepare()

        #expect(speech.phase == .ready)
    }

    @Test func aDownloadTheAppWasClosedOnGoesOnAtTheNextLaunch() async {
        let gate = PlayedGate()
        let closed = makeSetup("ru", models: PlayedSpeechModels(step: .zero, gate: gate))
        async let download: Void = closed.prepare()
        await gate.reached()

        let models = PlayedSpeechModels(step: .zero)
        let speech = SpeechSetup(models: models, defaults: defaults)
        await speech.resume()
        #expect(speech.phase == .ready)
        #expect(await models.prepared == ["ru"])

        await gate.open()
        await download
    }

    @Test func nothingIsDownloadedUnaskedWhenNothingWasStarted() async {
        let models = PlayedSpeechModels(step: .zero)
        let speech = makeSetup("ru", models: models)

        await speech.resume()

        #expect(await models.prepared.isEmpty)
    }

    @Test func aScreenThatClosesDoesNotStopTheDownload() async {
        let gate = PlayedGate()
        let speech = makeSetup("ru", models: PlayedSpeechModels(step: .zero, gate: gate))
        let screen = Task { await speech.prepare() }
        await gate.reached()

        screen.cancel()
        await gate.open()
        await screen.value

        #expect(speech.phase == .ready)
    }

    @Test func changingTheLanguageDuringADownloadShowsTheNewOne() async {
        let gate = PlayedGate()
        let speech = makeSetup("ru", models: PlayedSpeechModels(step: .zero, gate: gate))
        async let download: Void = speech.prepare()
        await gate.reached()

        speech.language = "uk"
        await speech.check()
        await gate.open()
        await download

        #expect(speech.phase == .missing(megabytes: 217))
    }

    private func makeSetup(
        _ language: String, models: PlayedSpeechModels = PlayedSpeechModels(step: .zero)
    ) -> SpeechSetup {
        let speech = SpeechSetup(models: models, defaults: defaults)
        speech.language = language
        return speech
    }
}
