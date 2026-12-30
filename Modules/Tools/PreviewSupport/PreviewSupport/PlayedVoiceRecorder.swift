import Domain
import Foundation
import Observation

#if DEBUG
/// Acts as a recorder and never touches the microphone.
@MainActor
@Observable
public final class PlayedVoiceRecorder: VoiceRecorder {
    public private(set) var phase = VoiceRecorderPhase.idle
    public private(set) var elapsed = 0.0
    public private(set) var levels: [Double] = []
    /// Thrown when the story starts, such as a microphone that isn't allowed.
    @ObservationIgnored public var startFailure: DomainError?
    /// Thrown when the story should go on after a pause, such as during a phone call.
    @ObservationIgnored public var resumeFailure: DomainError?

    /// Holds the start, as iOS does while it asks whether the microphone may be used.
    @ObservationIgnored public var permission: PlayedGate?

    public init() {}

    public func start(writingTo url: URL) async throws {
        await permission?.pass()
        if let startFailure { throw startFailure }
        elapsed = 83
        levels = (0..<60).map { 0.12 + 0.7 * abs(sin(Double($0) * 0.43) * cos(Double($0) * 0.17)) }
        phase = .recording
    }

    public func pause() {
        phase = .paused
    }

    public func resume() throws {
        if let resumeFailure { throw resumeFailure }
        phase = .recording
    }

    /// Ends the recording as a full disk would, with the seconds that were written until then.
    public func breakDown(kept: Double) {
        elapsed = kept
        phase = .broken
    }

    public func stop() -> Double {
        phase = .idle
        return elapsed
    }
}
#endif
