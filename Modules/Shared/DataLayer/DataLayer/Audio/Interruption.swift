import AVFoundation

/// Something else, such as a phone call, takes the microphone or gives it back.
enum Interruption: Sendable {
    case began
    case ended(mayGoOn: Bool)

    init?(_ notice: Notification) {
        guard let raw = notice.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return nil }
        if type == .began {
            self = .began
        } else {
            let options = notice.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            self = .ended(mayGoOn: AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume))
        }
    }
}
