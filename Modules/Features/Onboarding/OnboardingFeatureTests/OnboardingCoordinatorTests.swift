import Domain
import Foundation
import Library
import PreviewSupport
import SwiftUI
import Testing
@testable import OnboardingFeature

struct OnboardingCoordinatorTests {
    @Test func goingOnVisitsEveryStepAndThenOpensTheApp() {
        var timesDone = 0
        let coordinator = makeCoordinator { timesDone += 1 }
        var visited = [coordinator.step]

        for _ in OnboardingStep.allCases.dropFirst() {
            coordinator.goOn()
            visited.append(coordinator.step)
        }

        #expect(visited == [.language, .tell, .shape, .hold, .connect])
        #expect(timesDone == 0)
        coordinator.goOn()
        #expect(timesDone == 1)
    }

    @Test func nothingIsDownloadedWhileTheLanguageIsBeingChosen() async {
        let coordinator = makeCoordinator()

        await coordinator.speech.check()

        #expect(coordinator.preparation == nil)
        #expect(coordinator.speech.phase == .missing(megabytes: 217))
    }

    @Test(arguments: [OnboardingStep.tell, .connect])
    func leavingTheLanguagePreparesSpeech(for step: OnboardingStep) async throws {
        let coordinator = makeCoordinator()

        // What a swipe does, and what "Skip" and "Continue" come down to.
        coordinator.step = step

        try await #require(coordinator.preparation).value
        #expect(coordinator.speech.phase == .ready)
    }

    @Test func skippingLeadsToTheAIAndStillPreparesSpeech() async throws {
        var isDone = false
        let coordinator = makeCoordinator { isDone = true }

        coordinator.skip()

        #expect(coordinator.step == .connect)
        #expect(!isDone)
        try await #require(coordinator.preparation).value
        #expect(coordinator.speech.phase == .ready)
    }

    @Test func aFailedDownloadStopsNobodyAndIsTriedAgainOnTheNextWayPast() async throws {
        var isDone = false
        let coordinator = makeCoordinator(
            models: PlayedSpeechModels(step: .zero, failures: [DomainError.speechModelMissing])
        ) { isDone = true }
        coordinator.skip()
        try await #require(coordinator.preparation).value
        #expect(coordinator.speech.phase == .failed(.speechModelMissing))

        coordinator.step = .language
        coordinator.goOn()

        try await #require(coordinator.preparation).value
        #expect(coordinator.speech.phase == .ready)
        coordinator.skip()
        coordinator.goOn()
        #expect(isDone)
    }

    private func makeCoordinator(
        models: any SpeechModels = PlayedSpeechModels(step: .zero), onDone: @escaping () -> Void = {}
    ) -> OnboardingCoordinator {
        let speech = SpeechSetup(models: models, defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard)
        speech.language = "ru"
        return OnboardingCoordinator(
            speech: speech, isAIConnected: { false }, findAI: {}, connectAI: { _ in AnyView(EmptyView()) },
            onDone: onDone
        )
    }
}
