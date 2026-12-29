import Library
import Observation
import SwiftUI

/// The introduction: what the app does, and what it needs before the first story.
@Observable
public final class OnboardingCoordinator {
    let speech: SpeechSetup
    /// Swiping, "Continue" and "Skip" all end up here, so each of them starts the download.
    var step = OnboardingStep.language {
        didSet {
            if oldValue == .language, step != .language { prepareSpeech() }
        }
    }
    var isConnecting = false
    @ObservationIgnored let isAIConnected: () -> Bool
    /// Looks for an account that was connected before. `isAIConnected` is false until that is known.
    @ObservationIgnored let findAI: () async -> Void
    /// "Connect your AI", which belongs to another module. It gets the action that closes it.
    @ObservationIgnored let connectAI: (_ onDone: @escaping () -> Void) -> AnyView
    @ObservationIgnored private(set) var preparation: Task<Void, Never>?
    @ObservationIgnored private let onDone: () -> Void

    public init(
        speech: SpeechSetup, isAIConnected: @escaping () -> Bool, findAI: @escaping () async -> Void,
        connectAI: @escaping (_ onDone: @escaping () -> Void) -> AnyView, onDone: @escaping () -> Void
    ) {
        self.speech = speech
        self.isAIConnected = isAIConnected
        self.findAI = findAI
        self.connectAI = connectAI
        self.onDone = onDone
    }

    /// The next step, or the app itself after the last one.
    func goOn() {
        if let next = step.next { step = next } else { onDone() }
    }

    /// Past the demos, to the one step that asks for something.
    func skip() {
        step = .connect
    }

    /// The download goes on while the reader looks around, and after they are done here.
    private func prepareSpeech() {
        preparation = Task { [speech] in await speech.prepare() }
    }
}
