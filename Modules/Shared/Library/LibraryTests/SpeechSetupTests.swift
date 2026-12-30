import Domain
import Foundation
import PreviewSupport
import Testing
@testable import Library

struct SpeechSetupTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard

    @Test func aModelThatIsThereNeedsNoDownload() async {
        let models = PlayedSpeechModels(isReady: true)
        let speech = makeSetup("en", models: models)

        await speech.prepare()

        #expect(speech.phase == .ready)
        #expect(await models.prepared.isEmpty)
    }

    @Test(arguments: ["en", "ru"])
    func everyLanguageNeedsTheSameModelOnce(language: String) async {
        let models = PlayedSpeechModels(step: .zero)
        let speech = makeSetup(language, models: models)
        await speech.check()
        #expect(speech.phase == .missing(megabytes: 217))

        await speech.prepare()
        speech.language = "uk"
        await speech.prepare()

        #expect(speech.phase == .ready)
        #expect(await models.prepared == [language])
    }

    @Test(arguments: [("ru-UA", "ru"), ("en-US", "en"), ("en-GB", "en")])
    func aRegionUsesItsLanguage(region: String, language: String) async {
        let speech = makeSetup(region)

        await speech.loadLanguages()

        #expect(speech.language == language)
        #expect(speech.languages.map(\.id).sorted() == ["en", "ru", "uk"])
    }

    @Test func aLanguageNothingUnderstandsIsNotOffered() async {
        let speech = makeSetup("ga-IE")

        await speech.loadLanguages()

        #expect(speech.languages.map(\.id).contains(speech.language))
    }

    @Test(arguments: [(["uk-UA", "en-US"], "uk"), (["ga-IE", "ru-UA"], "ru"), (["ga-IE"], "en")])
    func theLanguageIsTheFirstOfThePhonesThatIsOffered(preferred: [String], language: String) async {
        let speech = SpeechSetup(models: PlayedSpeechModels(), defaults: defaults, preferred: preferred)

        await speech.loadLanguages()

        #expect(speech.language == language)
    }

    /// Someone who changes their phone's language later expects the app to follow, unless they picked one here.
    @Test func onlyAPickedLanguageIsRemembered() async {
        let speech = SpeechSetup(models: PlayedSpeechModels(), defaults: defaults)
        await speech.loadLanguages()
        #expect(defaults.string(forKey: "recordingLanguage") == nil)

        speech.language = "uk"

        #expect(SpeechSetup(models: PlayedSpeechModels(), defaults: defaults).language == "uk")
    }

    /// A recording that was waiting can have the model downloaded too.
    @Test func aModelThatCameAnotherWayIsNoticed() async throws {
        let models = PlayedSpeechModels(step: .zero)
        let speech = makeSetup("ru", models: models)
        await speech.check()
        #expect(speech.phase == .missing(megabytes: 217))

        try await models.prepare("ru") { _ in }
        await speech.resume()

        #expect(speech.phase == .ready)
    }

    @Test(arguments: [
        (DomainError.speechModelMissing as any Error, "online"), (DomainError.diskFull, "600 MB"),
        (CocoaError(.fileWriteOutOfSpace), "600 MB"), (DomainError.speechModelNotReady, "set up"),
    ])
    func aFailedDownloadSaysWhyAndCanBeTriedAgain(error: any Error, reason: String) async throws {
        let speech = makeSetup("uk", models: PlayedSpeechModels(step: .zero, failures: [error]))
        await speech.prepare()
        guard case .failed(let failure) = speech.phase else { return _ = Issue.record("It didn't fail") }
        #expect(SpeechSetup.explanation(of: failure).contains(reason))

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

    @Test func changingTheLanguageDuringADownloadGoesOnWithIt() async {
        let gate = PlayedGate()
        let models = PlayedSpeechModels(step: .zero, gate: gate)
        let speech = makeSetup("ru", models: models)
        async let download: Void = speech.prepare()
        await gate.reached()

        speech.language = "uk"
        await speech.check()
        guard case .preparing = speech.phase else { Issue.record("Shows \(speech.phase)"); return }
        await gate.open()
        await download

        #expect(speech.phase == .ready)
        #expect(await models.prepared == ["ru"])
    }

    private func makeSetup(
        _ language: String, models: PlayedSpeechModels = PlayedSpeechModels(step: .zero)
    ) -> SpeechSetup {
        let speech = SpeechSetup(models: models, defaults: defaults)
        speech.language = language
        return speech
    }
}
