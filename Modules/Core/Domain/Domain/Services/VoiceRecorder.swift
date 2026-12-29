import Foundation

/// Records one story at a time.
@MainActor
public protocol VoiceRecorder: AnyObject {
    var phase: VoiceRecorderPhase { get }
    var elapsed: Double { get }
    /// The latest loudness readings, 0 to 1, newest last.
    var levels: [Double] { get }

    func start(writingTo url: URL) async throws
    func pause()
    func resume()
    /// Ends the recording and returns how long it lasts.
    func stop() -> Double
}
