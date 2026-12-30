import Domain
import Foundation

#if DEBUG
/// Keeps recordings in memory only.
public actor InMemoryRecordingRepository: RecordingRepository {
    private var kept: [Recording]
    private let sounds: [Recording.ID: Double]
    private var saveFailure: (any Error)?
    private var deleteFailure: (any Error)?
    private let measuring: PlayedGate?
    private var isLocked = false
    private var hidden: Set<Recording.ID> = []

    /// `sounds` has the seconds of sound that recordings which were cut short left behind. `measuring` holds the
    /// repository while it finds that out.
    public init(
        _ recordings: [Recording] = [], sounds: [Recording.ID: Double] = [:], measuring: PlayedGate? = nil
    ) {
        kept = recordings
        self.measuring = measuring
        self.sounds = sounds
    }

    public func recordings() -> [Recording] {
        kept.filter { !hidden.contains($0.id) }.sorted { $0.createdAt > $1.createdAt }
    }

    public func create(_ recording: Recording) throws -> URL {
        if let saveFailure { throw saveFailure }
        kept.append(recording)
        return audioURL(for: recording.id)
    }

    public func save(_ recording: Recording) throws {
        guard let index = kept.firstIndex(where: { $0.id == recording.id }) else { throw DomainError.notFound }
        if let saveFailure { throw saveFailure }
        kept[index] = recording
    }

    /// Makes every save fail with `error`, until it is called with nil.
    public func failSaves(with error: (any Error)?) {
        saveFailure = error
    }

    /// Makes every delete fail with `error`, until it is called with nil.
    public func failDeletes(with error: (any Error)?) {
        deleteFailure = error
    }

    /// Makes the sounds unreadable, as a locked device does.
    public func lock(_ isLocked: Bool) {
        self.isLocked = isLocked
    }

    /// Leaves recordings out of the list, as a locked device does with those whose details it can't read.
    public func hide(_ ids: Set<Recording.ID>) {
        hidden = ids
    }

    public func canOpenSound(of id: Recording.ID) -> Bool { !isLocked }

    public func delete(_ id: Recording.ID) throws {
        if let deleteFailure { throw deleteFailure }
        kept.removeAll { $0.id == id }
    }

    public func audioURL(for id: Recording.ID) -> URL {
        .temporaryDirectory.appending(path: "\(id).aac")
    }

    public func soundLength(of id: Recording.ID) async -> Double? {
        await measuring?.pass()
        return sounds[id]
    }
}
#endif
