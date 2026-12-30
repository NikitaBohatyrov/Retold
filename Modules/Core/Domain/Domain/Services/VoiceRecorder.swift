import Foundation

/// Records one story at a time.
@MainActor
public protocol VoiceRecorder: AnyObject {
    var phase: VoiceRecorderPhase { get }
    /// The seconds told so far. It goes back only when the recorder broke down and lost the last of them.
    var elapsed: Double { get }
    /// The latest loudness readings, 0 to 1, newest last.
    var levels: [Double] { get }

    func start(writingTo url: URL) async throws
    func pause()
    /// Goes on after a pause. Throws when the microphone can't be taken back, and stays paused.
    func resume() throws
    /// Ends the recording and returns how long it lasts.
    func stop() -> Double
}
