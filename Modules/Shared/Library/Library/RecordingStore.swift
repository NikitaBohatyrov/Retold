import Domain
import Foundation
import Observation
import OSLog
import UIKit

/// Every recording in the app, and the work running on them. The recordings and the books both read it.
///
/// The work belongs to the store and not to a screen, so leaving a screen never stops it. Recordings are worked on one
/// at a time, because the speech model takes a few hundred megabytes for each.
@Observable
public final class RecordingStore {
    @ObservationIgnored private let log = Logger(subsystem: "com.retold.app", category: "recordings")
    /// Newest first. A story that is being told is not among them yet.
    public private(set) var recordings: [Recording] = []
    /// The recordings still to be written down and summarised. The first one is being worked on.
    public private(set) var queue: [Recording.ID] = []
    /// The share of the speech model that is there, while the first in the queue waits for it. At 1 the model is being
    /// fitted to the device.
    public private(set) var modelDownload: Double?
    public private(set) var isLoaded = false

    /// The story being told now, which must not be taken for one that was cut short.
    @ObservationIgnored private var telling: Recording.ID?
    /// Deleted or discarded since the app opened. A list that was read before must not bring them back.
    @ObservationIgnored private var gone: Set<Recording.ID> = []
    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private var unlocks: Task<Void, Never>?
    @ObservationIgnored private let repository: any RecordingRepository
    @ObservationIgnored private let process: ProcessRecordingUseCase

    public init(repository: any RecordingRepository, process: ProcessRecordingUseCase) {
        self.repository = repository
        self.process = process
    }

    /// Reads what is kept, brings back stories that were cut short, and goes on with unfinished work. It returns once
    /// the list is there, not when the work is done.
    public func load() async throws {
        guard !isLoaded else { return }
        try await read()
        guard !isLoaded else { return }
        isLoaded = true
        goOn()
        followUnlocks()
    }

    /// Takes in every recording on disk that isn't in the list yet.
    private func read() async throws {
        var kept: [Recording] = []
        for recording in try await repository.recordings() {
            if recording.stage != .recording {
                kept.append(recording)
            } else if recording.id != telling, self[recording.id] == nil, let story = await recover(recording) {
                kept.append(story)
            }
        }
        // Another screen may have read them during the wait, or a story may have been finished.
        let added = kept.filter { self[$0.id] == nil && !gone.contains($0.id) }.map(waitingForATap)
        recordings = (recordings + added).sorted { $0.createdAt > $1.createdAt }
    }

    /// Takes up all work that can go on without the reader: what was interrupted, or waited for the speech model.
    public func goOn() {
        // Oldest first, the order the stories were told in.
        for recording in recordings.reversed() where recording.goesOnByItself { enqueue(recording.id) }
    }

    /// Works on a recording again because the reader asked for it.
    public func retry(_ id: Recording.ID) {
        guard var recording = self[id], !queue.contains(id) else { return }
        recording.attempts = 0
        replace(recording)
        enqueue(id)
    }

    /// Returns once nothing is left to work on.
    public func finishWork() async {
        while let job { await job.value }
    }

    // MARK: - Telling a story

    /// Makes a place for a story before it is told, so it is found again if the app closes in the middle of it.
    /// Returns where its sound is to be written.
    public func begin(_ recording: Recording) async throws -> URL {
        telling = recording.id
        return try await repository.create(recording)
    }

    /// Keeps what is known about the story being told up to date, such as its language.
    public func update(_ recording: Recording) async {
        await save(recording)
    }

    /// Takes a told story into the list and has it written down. When it can't be saved it is in the list all the same,
    /// with what went wrong. Its sound is on disk already.
    public func finish(_ recording: Recording) async {
        var recording = recording
        recording.stage = .recorded
        recordings.insert(recording, at: 0)
        telling = nil
        if let failure = await save(recording) {
            recording.failure = failure
            replace(recording)
        } else {
            enqueue(recording.id)
        }
    }

    /// Drops a story that was not to be kept.
    public func discard(_ id: Recording.ID) async throws {
        try await repository.delete(id)
        gone.insert(id)
        telling = nil
    }

    // MARK: - Recordings

    /// Takes in a finished recording that was made elsewhere, with a copy of its sound.
    func add(_ recording: Recording, sound: URL) async throws {
        do {
            let place = try await repository.create(recording)
            try Data(contentsOf: sound).write(to: place, options: .completeFileProtectionUnlessOpen)
        } catch {
            try? await repository.delete(recording.id)
            throw DomainError(error, otherwise: .notSaved)
        }
        gone.remove(recording.id)
        recordings = (recordings + [recording]).sorted { $0.createdAt > $1.createdAt }
    }

    public func audioURL(for id: Recording.ID) async throws -> URL {
        try await repository.audioURL(for: id)
    }

    /// Deletes recordings and stops the work on them. What that work still wants to save is refused by the repository.
    public func delete(_ ids: Set<Recording.ID>) async throws {
        for id in ids {
            try await repository.delete(id)
            gone.insert(id)
            recordings.removeAll { $0.id == id }
            if queue.first == id {
                // It leaves the queue when the work has really ended, so the next one never runs beside it.
                job?.cancel()
            } else {
                queue.removeAll { $0 == id }
            }
        }
    }

    public subscript(id: Recording.ID) -> Recording? {
        recordings.first { $0.id == id }
    }

    // MARK: - Work

    private func enqueue(_ id: Recording.ID) {
        guard self[id] != nil, !queue.contains(id) else { return }
        queue.append(id)
        if job == nil { workOnNext() }
    }

    private func workOnNext() {
        guard let id = queue.first else { return job = nil }
        job = Task {
            await work(on: id)
            queue.removeFirst()
            workOnNext()
        }
    }

    private func work(on id: Recording.ID) async {
        guard let recording = self[id] else { return }
        let done = await process(recording) { [weak self] share in
            Task { @MainActor in self?.downloaded(share, for: id) }
        }
        modelDownload = nil
        if let failure = done.failure { log.error("Work on \(id) stopped: \(failure.rawValue, privacy: .public)") }
        replace(done)
    }

    private func downloaded(_ share: Double?, for id: Recording.ID) {
        guard queue.first == id else { return }
        modelDownload = share
    }

    /// Nothing can be opened while the device is locked. Recordings that were left out because of that come into the
    /// list afterwards, and work that was stopped by it goes on.
    private func followUnlocks() {
        unlocks = Task { [weak self] in
            let notices = NotificationCenter.default
                .notifications(named: UIApplication.protectedDataDidBecomeAvailableNotification).map { _ in }
            for await _ in notices {
                try? await self?.read()
                self?.goOn()
            }
        }
    }

    // MARK: - Recovery

    /// Turns a story the app closed on into a finished recording, as long as its sound goes.
    private func recover(_ recording: Recording) async -> Recording? {
        guard let length = await repository.soundLength(of: recording.id) else {
            try? await repository.delete(recording.id)
            return nil
        }
        var recording = recording
        recording.duration = length
        recording.stage = .recorded
        await save(recording)
        return recording
    }

    /// Work that was cut off too often needs the reader's word to go on, so it has to say that it stopped.
    private func waitingForATap(_ recording: Recording) -> Recording {
        guard recording.stage != .ready, recording.failure == nil, !recording.goesOnByItself else { return recording }
        var recording = recording
        recording.failure = .interrupted
        return recording
    }

    @discardableResult
    private func save(_ recording: Recording) async -> DomainError? {
        do {
            try await repository.save(recording)
            return nil
        } catch {
            log.error("Saving \(recording.id) failed: \(error.localizedDescription, privacy: .public)")
            return DomainError(error, otherwise: .notSaved)
        }
    }

    private func replace(_ recording: Recording) {
        guard let index = recordings.firstIndex(where: { $0.id == recording.id }) else { return }
        recordings[index] = recording
    }
}
