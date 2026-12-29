import Foundation

/// Plays a stretch of a recording, so a passage can be heard as it was told.
@MainActor
public protocol VoicePlayer: AnyObject {
    /// What is playing: a passage, a moment or a recording, by its id.
    var playing: String? { get }
    var time: Double { get }

    /// Plays to `end`, or to the end of the recording.
    func play(_ id: String, from url: URL, start: Double, end: Double?) throws
    func stop()
}
