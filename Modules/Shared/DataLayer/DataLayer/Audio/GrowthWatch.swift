/// Notices a sound file that no longer grows. A recorder on a full disk can go on counting the time while nothing it
/// hears is kept.
struct GrowthWatch {
    /// Seconds without a new byte. The system may collect several seconds of sound before it writes them.
    static let patience = 30.0

    private(set) var size: UInt64 = 0
    /// When the last byte was seen, in seconds into the recording.
    private(set) var grewAt = 0.0

    /// Whether the file has stood still for too long, `time` seconds into the recording.
    mutating func hasStalled(size: UInt64, at time: Double) -> Bool {
        if size != self.size {
            self.size = size
            grewAt = time
        }
        return time - grewAt >= Self.patience
    }
}
