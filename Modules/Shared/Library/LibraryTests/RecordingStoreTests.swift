import Domain
import Foundation
import Library
import PreviewSupport
import Testing
import UIKit

@Suite(.timeLimit(.minutes(1)))
struct RecordingStoreTests {
    private let gate = PlayedGate()

    // MARK: Telling a story

    @Test func aStoryIsOnDiskBeforeItIsTold() async throws {
        let repository = InMemoryRecordingRepository()
        let store = makeStore(repository)

        _ = try await store.begin(story("r-now"))

        #expect(await repository.recordings().map(\.stage) == [.recording])
        #expect(store.recordings.isEmpty)
    }

    @Test func aStoryTheAppClosedOnComesBackAndIsWrittenDown() async throws {
        let store = makeStore(InMemoryRecordingRepository([story("r-cut")], sounds: ["r-cut": 2_400]))

        try await store.load()
        #expect(store["r-cut"]?.duration == 2_400)
        await store.finishWork()

        #expect(store["r-cut"]?.stage == .ready)
    }

    @Test func aStoryWithoutAnySoundLeavesNothingBehind() async throws {
        let repository = InMemoryRecordingRepository([story("r-empty")])
        let store = makeStore(repository)

        try await store.load()

        #expect(store.recordings.isEmpty)
        #expect(await repository.recordings().isEmpty)
    }

    @Test func theStoryBeingToldIsNotTakenForALostOne() async throws {
        let repository = InMemoryRecordingRepository(sounds: ["r-now": 5])
        let store = makeStore(repository)
        _ = try await store.begin(story("r-now"))

        try await store.load()
        #expect(store.recordings.isEmpty)

        await store.finish(story("r-now"))
        #expect(store.recordings.map(\.id) == ["r-now"])
    }

    @Test func aStoryThatCannotBeSavedStaysWithItsReason() async throws {
        let repository = InMemoryRecordingRepository()
        let store = makeStore(repository)
        _ = try await store.begin(story("r-now"))
        await repository.failSaves(with: CocoaError(.fileWriteOutOfSpace))

        await store.finish(story("r-now"))
        #expect(store["r-now"]?.failure == .diskFull)

        await repository.failSaves(with: nil)
        store.retry("r-now")
        await store.finishWork()
        #expect(await repository.recordings().map(\.stage) == [.ready])
    }

    // MARK: Work

    @Test func theListIsThereBeforeTheWorkIsDone() async throws {
        let store = makeStore(InMemoryRecordingRepository([recorded("r-one")]), PlayedTranscriber(gate: gate))

        try await store.load()

        #expect(store.recordings.map(\.stage) == [.recorded])
        #expect(store.queue == ["r-one"])
        await gate.open()
        await store.finishWork()
        #expect(store.recordings.map(\.stage) == [.ready])
    }

    /// SwiftUI cancels a screen's task when the reader goes somewhere else.
    @Test func leavingTheScreenDoesNotStopTheWork() async throws {
        let store = makeStore(InMemoryRecordingRepository([recorded("r-one")]), PlayedTranscriber(gate: gate))
        let screen = Task { try await store.load() }
        await gate.reached()

        screen.cancel()
        await gate.open()
        await store.finishWork()

        #expect(store["r-one"]?.stage == .ready)
    }

    @Test func recordingsAreWrittenDownOneAtATime() async throws {
        let transcriber = PlayedTranscriber(gate: gate)
        let store = makeStore(
            InMemoryRecordingRepository([recorded("r-new", daysAgo: 1), recorded("r-old", daysAgo: 2)]), transcriber
        )

        try await store.load()
        await gate.reached()
        store.retry("r-new")

        #expect(store.queue == ["r-old", "r-new"])
        #expect(await transcriber.heard.count == 1)
        await gate.open()
        await store.finishWork()
        #expect(await transcriber.heard.count == 2)
    }

    @Test func aRecordingWithoutSpeechIsNotTriedOnEveryLaunch() async throws {
        let repository = InMemoryRecordingRepository([recorded("r-silent")])
        let first = makeStore(repository, PlayedTranscriber([]))
        try await first.load()
        await first.finishWork()

        let transcriber = PlayedTranscriber()
        let second = makeStore(repository, transcriber)
        try await second.load()
        await second.finishWork()

        #expect(second["r-silent"]?.failure == .nothingHeard)
        #expect(await transcriber.heard.isEmpty)
    }

    @Test func workThatClosedTheAppTwiceSaysThatItStopped() async throws {
        var recording = recorded("r-heavy")
        recording.attempts = 2
        let store = makeStore(InMemoryRecordingRepository([recording]))

        try await store.load()
        #expect(store.queue.isEmpty)
        #expect(store["r-heavy"]?.failure == .interrupted)

        store.retry("r-heavy")
        await store.finishWork()
        #expect(store["r-heavy"]?.stage == .ready)
    }

    @Test(.timeLimit(.minutes(1)))
    func workThatALockedDeviceStoppedGoesOnWhenItIsUnlocked() async throws {
        let repository = InMemoryRecordingRepository([recorded("r-one")])
        await repository.lock(true)
        let store = makeStore(repository, PlayedTranscriber(failures: [CocoaError(.fileReadNoPermission)]))
        try await store.load()
        await store.finishWork()
        #expect(store["r-one"]?.failure == .deviceLocked)

        await repository.lock(false)
        while store["r-one"]?.stage != .ready, !Task.isCancelled {
            // Posted until the store listens, which it starts to do in a task of its own.
            NotificationCenter.default.post(
                name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil
            )
            await Task.yield()
        }

        #expect(store["r-one"]?.stage == .ready)
    }

    @Test(.timeLimit(.minutes(1)))
    func recordingsThatWereLockedAtTheLaunchComeIntoTheList() async throws {
        let repository = InMemoryRecordingRepository([recorded("r-new"), recorded("r-old", daysAgo: 2)])
        await repository.hide(["r-old"])
        let store = makeStore(repository)
        try await store.load()
        #expect(store.recordings.map(\.id) == ["r-new"])

        await repository.hide([])
        while store.recordings.count < 2, !Task.isCancelled {
            NotificationCenter.default.post(
                name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil
            )
            await Task.yield()
        }

        #expect(store.recordings.map(\.id) == ["r-new", "r-old"])
    }

    @Test func theDownloadOfTheModelIsShown() async throws {
        let store = makeStore(
            InMemoryRecordingRepository([recorded("r-one")]),
            PlayedTranscriber(download: { [gate] report in
                report(0.4)
                await gate.pass()
                report(1)
            })
        )
        try await store.load()
        await gate.reached()
        await Task { @MainActor in }.value

        #expect(store.modelDownload == 0.4)
        await gate.open()
        await store.finishWork()
        #expect(store.modelDownload == nil)
    }

    @Test func theDownloadIsOverWhenTheStoryIsListenedTo() async throws {
        let store = makeStore(
            InMemoryRecordingRepository([recorded("r-one")]),
            PlayedTranscriber(gate: gate, download: { $0(1) })
        )
        try await store.load()
        await gate.reached()
        await Task { @MainActor in }.value

        #expect(store.queue == ["r-one"])
        #expect(store.modelDownload == nil)
        await gate.open()
        await store.finishWork()
    }

    // MARK: Deleting

    @Test func aRecordingDeletedWhileTheListIsReadStaysDeleted() async throws {
        let repository = InMemoryRecordingRepository([story("r-cut")], sounds: ["r-cut": 60], measuring: gate)
        let store = makeStore(repository)
        _ = try await store.begin(story("r-now"))
        await store.finish(story("r-now"))
        await store.finishWork()
        let list = Task { try await store.load() }
        await gate.reached()

        try await store.delete(["r-now"])
        await gate.open()
        try await list.value
        await store.finishWork()

        #expect(store.recordings.map(\.id) == ["r-cut"])
    }

    @Test func aRecordingDeletedDuringTheWorkStaysDeleted() async throws {
        let repository = InMemoryRecordingRepository([recorded("r-gone", daysAgo: 2), recorded("r-next", daysAgo: 1)])
        let store = makeStore(repository, PlayedTranscriber(gate: gate))
        try await store.load()
        await gate.reached()

        try await store.delete(["r-gone"])
        await gate.open()
        await store.finishWork()

        #expect(store.recordings.map(\.id) == ["r-next"])
        #expect(await repository.recordings().map(\.id) == ["r-next"])
        #expect(store["r-next"]?.stage == .ready)
    }

    @Test func aDiscardedStoryIsGone() async throws {
        let repository = InMemoryRecordingRepository()
        let store = makeStore(repository)
        _ = try await store.begin(story("r-now"))

        try await store.discard("r-now")

        #expect(await repository.recordings().isEmpty)
    }

    private func makeStore(
        _ repository: InMemoryRecordingRepository, _ transcriber: PlayedTranscriber = PlayedTranscriber()
    ) -> RecordingStore {
        RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: transcriber, digester: PlayedDigester()
        ))
    }

    /// A story that is being told, or was when the app closed.
    private func story(_ id: String) -> Recording {
        var recording = Recording(id: id, duration: 0)
        recording.stage = .recording
        return recording
    }

    private func recorded(_ id: String, daysAgo: Double = 1) -> Recording {
        Recording(id: id, createdAt: .now.addingTimeInterval(-86_400 * daysAgo), duration: 60)
    }
}
