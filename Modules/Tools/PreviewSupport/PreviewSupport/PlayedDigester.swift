import Domain

#if DEBUG
/// Gives every recording the same summary.
public struct PlayedDigester: Digester {
    public init() {}

    public func digest(_ recording: Recording) async throws -> RecordingDigest {
        RecordingDigest(title: "The house by the sea", summary: "A childhood on the coast.")
    }
}
#endif
