import Foundation

/// Keeps recordings: the sound, what was said and what it is about.
nonisolated protocol RecordingRepository: Sendable {
    /// Every recording, newest first.
    func recordings() async throws -> [Recording]
    func save(_ recording: Recording) async throws
    func delete(_ id: Recording.ID) async throws
    /// Where a recording's sound is, or will be written. Its folder exists once this returns.
    func audioURL(for id: Recording.ID) async throws -> URL
}
