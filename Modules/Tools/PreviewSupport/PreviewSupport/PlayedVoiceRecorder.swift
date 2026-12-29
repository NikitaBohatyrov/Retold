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

    public init() {}

    public func start(writingTo url: URL) async throws {
        elapsed = 83
        levels = (0..<60).map { 0.12 + 0.7 * abs(sin(Double($0) * 0.43) * cos(Double($0) * 0.17)) }
        phase = .recording
    }

    public func pause() {
        phase = .paused
    }

    public func resume() {
        phase = .recording
    }

    public func stop() -> Double {
        phase = .idle
        return elapsed
    }
}
#endif
