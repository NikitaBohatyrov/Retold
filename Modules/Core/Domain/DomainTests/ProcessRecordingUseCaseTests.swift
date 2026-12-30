import Domain
import Foundation
import PreviewSupport
import Testing

@Suite(.timeLimit(.minutes(1)))
struct ProcessRecordingUseCaseTests {
    private let told = Recording(id: "r-one", duration: 60)
    private let repository = InMemoryRecordingRepository([Recording(id: "r-one", duration: 60)])

    @Test func aFailedTranscriptionCanBeTriedAgain() async throws {
        let process = makeProcess(PlayedTranscriber(failures: [DomainError.speechModelMissing]))

        let failed = await process(told)
        #expect(failed.failure == .speechModelMissing)
        #expect(try await repository.recordings() == [failed])

        let done = await process(failed)
        #expect(done.stage == .ready)
        #expect(done.failure == nil)
        #expect(try await repository.recordings() == [done])
    }

    @Test func aFailedSummaryKeepsTheTranscript() async throws {
        let transcriber = PlayedTranscriber()
        let process = makeProcess(transcriber, PlayedDigester(failures: [URLError(.unknown)]))

        let failed = await process(told)
        #expect(failed.failure == .transcriptionFailed)
        #expect(try await repository.recordings().first?.transcript.isEmpty == false)

        #expect(await process(failed).stage == .ready)
        #expect(await transcriber.heard.count == 1)
    }

    @Test func aTranscriptThatCannotBeSavedIsNotMadeAgain() async {
        let gate = PlayedGate()
        let transcriber = PlayedTranscriber(gate: gate)
        let process = makeProcess(transcriber)
        async let work = process(told)
        await gate.reached()
        await repository.failSaves(with: CocoaError(.fileWriteOutOfSpace))
        await gate.open()

        let failed = await work
        #expect(failed.failure == .diskFull)

        await repository.failSaves(with: nil)
        #expect(await process(failed).stage == .ready)
        #expect(await transcriber.heard.count == 1)
    }

    /// Recognisers answer a cancellation with the part they had.
    @Test func cancelledWorkNeverSavesAPartAsTheWhole() async throws {
        let gate = PlayedGate()
        let process = makeProcess(PlayedTranscriber(gate: gate))
        let work = Task { await process(told) }
        await gate.reached()

        work.cancel()
        await gate.open()

        #expect(await work.value.failure == nil)
        let kept = try #require(await repository.recordings().first)
        #expect(kept.stage == .recorded)
        #expect(kept.transcript.isEmpty)
        #expect(kept.goesOnByItself)
    }

    @Test func workThatKeepsClosingTheAppWaitsForTheReader() async throws {
        let gate = PlayedGate()
        let process = makeProcess(PlayedTranscriber(gate: gate))
        // Work that never ends is what a closed app leaves on disk.
        let first = Task { await process(told) }
        await gate.reached()
        let once = try #require(await repository.recordings().first)
        #expect(once.goesOnByItself)

        let second = Task { await process(once) }
        await gate.reached(2)
        #expect(try await repository.recordings().first?.goesOnByItself == false)

        await gate.open()
        _ = await (first.value, second.value)
    }

    @Test func aDownloadThatIsCutOffDoesNotCountAsAnAttempt() async throws {
        let gate = PlayedGate()
        let process = makeProcess(PlayedTranscriber(download: { _ in await gate.pass() }))
        let first = Task { await process(told) }
        let second = Task { await process(told) }
        await gate.reached(2)

        #expect(try await repository.recordings().first?.attempts == 0)

        await gate.open()
        _ = await (first.value, second.value)
    }

    @Test func aLockedDeviceIsNoFailureOfTheRecording() async {
        let process = makeProcess(PlayedTranscriber(failures: [CocoaError(.fileReadNoPermission)]))
        await repository.lock(true)

        let stopped = await process(told)
        #expect(stopped.failure == .deviceLocked)
        #expect(stopped.goesOnByItself)
    }

    private func makeProcess(
        _ transcriber: PlayedTranscriber, _ digester: PlayedDigester = PlayedDigester()
    ) -> ProcessRecordingUseCase {
        ProcessRecordingUseCase(repository: repository, transcriber: transcriber, digester: digester)
    }
}
