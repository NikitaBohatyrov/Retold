import Domain
import Foundation

/// Can't play anything, as during a phone call.
@MainActor
final class SilentPlayer: VoicePlayer {
    let playing: String? = nil
    let time = 0.0

    func play(_ id: String, from url: URL, start: Double, end: Double?) throws {
        throw CocoaError(.fileReadUnknown)
    }

    func stop() {}
}
