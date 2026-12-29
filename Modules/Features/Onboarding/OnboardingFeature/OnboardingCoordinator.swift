import Library
import Observation
import SwiftUI

/// The introduction: what the app does, and what it needs before the first story.
@Observable
public final class OnboardingCoordinator {
    let speech: SpeechSetup
    var isConnecting = false
    @ObservationIgnored let isAIConnected: () -> Bool
    /// "Connect your AI", which belongs to another module. It gets the action that closes it.
    @ObservationIgnored let connectAI: (_ onDone: @escaping () -> Void) -> AnyView
    @ObservationIgnored private let onDone: () -> Void

    public init(
        speech: SpeechSetup, isAIConnected: @escaping () -> Bool,
        connectAI: @escaping (_ onDone: @escaping () -> Void) -> AnyView, onDone: @escaping () -> Void
    ) {
        self.speech = speech
        self.isAIConnected = isAIConnected
        self.connectAI = connectAI
        self.onDone = onDone
    }

    /// The download goes on while the reader looks around, and after they are done here.
    func leftLanguage() {
        Task { [speech] in await speech.prepare() }
    }

    func finish() { onDone() }
}
