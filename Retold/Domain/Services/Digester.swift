import Foundation

/// Says what a transcribed recording is about.
nonisolated protocol Digester: Sendable {
    func digest(_ recording: Recording) async throws -> RecordingDigest
}
