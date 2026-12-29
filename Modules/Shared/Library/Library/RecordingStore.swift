import Domain
import Foundation
import Observation
import OSLog

/// Every recording in the app, and the work running on them. The recordings and the books both read it.
@Observable
public final class RecordingStore {
    @ObservationIgnored private let log = Logger(subsystem: "com.retold.app", category: "recordings")
    public private(set) var recordings: [Recording] = []
    public private(set) var working: Set<Recording.ID> = []
    public private(set) var failures: [Recording.ID: DomainError] = [:]
    public private(set) var isLoaded = false

    @ObservationIgnored private let repository: any RecordingRepository
    @ObservationIgnored private let process: ProcessRecordingUseCase

    public init(repository: any RecordingRepository, process: ProcessRecordingUseCase) {
        self.repository = repository
        self.process = process
    }

    /// Reads what is kept, then goes on with recordings the app did not finish before it closed.
    public func load() async throws {
        guard !isLoaded else { return }
        recordings = try await repository.recordings()
        isLoaded = true
        for recording in recordings where recording.stage != .ready {
            await work(on: recording.id)
        }
    }

    public func audioURL(for id: Recording.ID) async throws -> URL {
        try await repository.audioURL(for: id)
    }

    public func add(_ recording: Recording) async throws {
        try await repository.save(recording)
        recordings.insert(recording, at: 0)
        await work(on: recording.id)
    }

    /// Transcribes and summarises a recording. Its row shows the progress, and what went wrong if it stops.
    public func work(on id: Recording.ID) async {
        guard let recording = self[id], !working.contains(id) else { return }
        working.insert(id)
        failures[id] = nil
        defer { working.remove(id) }
        do {
            replace(try await process(recording))
        } catch is CancellationError {
            return
        } catch {
            log.error("Processing \(id) failed: \(String(describing: error), privacy: .public)")
            failures[id] = error as? DomainError ?? .transcriptionFailed
            // The transcript may be saved although the summary failed.
            if let kept = try? await repository.recordings().first(where: { $0.id == id }) { replace(kept) }
        }
    }

    public func delete(_ ids: Set<Recording.ID>) async throws {
        for id in ids {
            try await repository.delete(id)
            recordings.removeAll { $0.id == id }
        }
    }

    /// Drops the empty folder of a recording that was cancelled.
    public func discard(_ id: Recording.ID) async {
        try? await repository.delete(id)
    }

    public subscript(id: Recording.ID) -> Recording? {
        recordings.first { $0.id == id }
    }

    private func replace(_ recording: Recording) {
        guard let index = recordings.firstIndex(where: { $0.id == recording.id }) else { return }
        recordings[index] = recording
    }
}
