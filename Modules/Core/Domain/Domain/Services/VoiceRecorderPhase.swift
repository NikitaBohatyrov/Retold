public enum VoiceRecorderPhase: Sendable {
    case idle, recording, paused
    /// The recording ended by itself, for example on a full disk. What was told until then is kept.
    case broken
}
