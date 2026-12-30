import Foundation

/// Keeps recordings: the sound, what was said and what it is about.
public protocol RecordingRepository: Sendable {
    /// Every recording, newest first. One whose stage is still `recording` was cut short, or is being told now.
    func recordings() async throws -> [Recording]
    /// Makes a place for a story before it is told, and returns where its sound is to be written.
    func create(_ recording: Recording) async throws -> URL
    /// Updates a recording. Throws `notFound` for one that was deleted, so work that ends late can't bring it back.
    func save(_ recording: Recording) async throws
    func delete(_ id: Recording.ID) async throws
    /// Where a recording's sound is.
    func audioURL(for id: Recording.ID) async throws -> URL
    /// Whether the sound can be opened now. It is encrypted while the device is locked.
    func canOpenSound(of id: Recording.ID) async -> Bool
    /// The seconds of sound that were kept, 0 when they can't be counted, or nil when there is no sound at all.
    func soundLength(of id: Recording.ID) async -> Double?
}
