import Domain
import Foundation
import Observation

#if DEBUG
/// Says it is playing and makes no sound.
@MainActor
@Observable
public final class PlayedVoicePlayer: VoicePlayer {
    public private(set) var playing: String?
    public private(set) var time = 0.0

    public init() {}

    public func play(_ id: String, from url: URL, start: Double, end: Double?) {
        playing = id
        time = start
    }

    public func stop() {
        playing = nil
    }
}
#endif
