import Domain

#if DEBUG
/// Gives every recording the same summary, after the failures it was given.
public actor PlayedDigester: Digester {
    private var failures: [any Error]

    public init(failures: [any Error] = []) {
        self.failures = failures
    }

    public func digest(_ recording: Recording) async throws -> RecordingDigest {
        if !failures.isEmpty { throw failures.removeFirst() }
        return RecordingDigest(title: "The house by the sea", summary: "A childhood on the coast.")
    }
}
#endif
