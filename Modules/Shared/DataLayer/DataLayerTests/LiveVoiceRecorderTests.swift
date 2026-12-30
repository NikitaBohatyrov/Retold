import AVFoundation
import Domain
import Foundation
import Testing
@testable import DataLayer

/// The real recorder with a played microphone. What it does here decides how much of a story is kept.
@MainActor @Suite(.timeLimit(.minutes(1)))
final class LiveVoiceRecorderTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private let notices = NotificationCenter()
    private var parts: [PlayedPartRecorder] = []
    private var isMicrophoneTaken = false
    private var hasRoom = true

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    @Test func aPausedStoryGoesOnInAPartOfItsOwn() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)

        recorder.pause()
        #expect(recorder.phase == .paused)
        #expect(recorder.elapsed == 60)
        try recorder.resume()
        try await hear(30, with: recorder)

        #expect(recorder.stop() == 90)
        #expect(parts.map(\.url.lastPathComponent) == ["audio.aac", "part-10.aac"])
    }

    @Test func aStoryIsNotStartedOnAFullPhone() async {
        hasRoom = false
        let recorder = makeRecorder()

        await #expect(throws: DomainError.diskFull) { try await recorder.start(writingTo: self.sound) }
        #expect(recorder.phase == .idle)
    }

    @Test func aCallThatNobodyAnswersDoesNotEndTheStory() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)

        try await interrupt(recorder)
        #expect(recorder.elapsed == 60)
        endInterruption()

        try await until { recorder.phase == .recording }
        #expect(parts.count == 2)
    }

    @Test func aMicrophoneThatIsFreeALittleLateIsTakenThen() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)
        try await interrupt(recorder)
        isMicrophoneTaken = true
        endInterruption()
        try await Task.sleep(for: .milliseconds(30))
        #expect(recorder.phase == .paused)

        isMicrophoneTaken = false

        try await until { recorder.phase == .recording }
    }

    @Test func afterACallTheTellerDecidesWhenToGoOn() async throws {
        let recorder = try await startedRecorder(ringing: .zero)
        try await hear(60, with: recorder)

        try await interrupt(recorder)
        endInterruption()

        try await settle()
        #expect(recorder.phase == .paused)
    }

    @Test func aStoryTheTellerPausedStaysPausedWhenThePhoneRings() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)
        recorder.pause()

        post(.began)
        endInterruption()

        try await settle()
        #expect(recorder.phase == .paused)
    }

    @Test func aMicrophoneThatIsStillTakenLeavesTheStoryPaused() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)
        recorder.pause()
        isMicrophoneTaken = true

        #expect(throws: DomainError.recordingFailed) { try recorder.resume() }
        #expect(recorder.phase == .paused)

        isMicrophoneTaken = false
        try recorder.resume()
        #expect(recorder.phase == .recording)
        #expect(recorder.elapsed == 60)
    }

    /// The recorder goes on counting, and nothing it hears is written.
    @Test func onAFullDiskOnlyTheTimeThatWasKeptCounts() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)

        try parts[0].hear(GrowthWatch.patience, isKept: false)

        try await until { recorder.phase == .broken }
        #expect(recorder.elapsed == 60)
        #expect(recorder.stop() == 60)
    }

    /// The system may report the full disk before the file has stood still for long.
    @Test func whatWasNotWrittenBeforeAFailureDoesNotCount() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)
        try await hear(20, isKept: false, with: recorder)

        parts[0].fail()

        try await until { recorder.phase == .broken }
        #expect(recorder.elapsed == 60)
    }

    @Test func aStoryOfWhichNothingWasWrittenHasNoLength() async throws {
        let recorder = try await startedRecorder()

        try parts[0].hear(GrowthWatch.patience, isKept: false)

        try await until { recorder.phase == .broken }
        #expect(recorder.elapsed == 0)
    }

    @Test func aRecorderThatStopsByItselfEndsTheStoryAndKeepsItsTime() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)

        parts[0].stop()

        try await until { recorder.phase == .broken }
        #expect(recorder.elapsed == 60)
    }

    @Test func aFailureOfAnEndedPartLeavesTheNextOneAlone() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)
        recorder.pause()
        try recorder.resume()

        parts[0].fail()
        try await settle()
        #expect(recorder.phase == .recording)

        try await hear(5, with: recorder)
        parts[1].fail()
        try await until { recorder.phase == .broken }
    }

    @Test func theStoryEndsWhenTheSystemsAudioRestarts() async throws {
        let recorder = try await startedRecorder()
        try await hear(60, with: recorder)

        notices.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil)

        try await until { recorder.phase == .broken }
        #expect(recorder.elapsed == 60)
    }

    // MARK: - Playing

    private var sound: URL { folder.appending(path: "audio.aac") }

    private func makeRecorder(ringing: Duration = .seconds(45)) -> LiveVoiceRecorder {
        LiveVoiceRecorder(device: RecordingDevice(
            isMicrophoneAllowed: { true },
            hasRoom: { [unowned self] _ in hasRoom },
            takeMicrophone: { [unowned self] in if isMicrophoneTaken { throw CocoaError(.featureUnsupported) } },
            returnMicrophone: {},
            makePart: { [unowned self] url in
                let part = try PlayedPartRecorder(url: url)
                parts.append(part)
                return part
            },
            notices: notices, ringing: ringing, pace: .milliseconds(2)
        ))
    }

    private func startedRecorder(ringing: Duration = .seconds(45)) async throws -> LiveVoiceRecorder {
        let recorder = makeRecorder(ringing: ringing)
        try await recorder.start(writingTo: sound)
        // Its followers have to be listening before anything happens.
        try await settle()
        return recorder
    }

    /// Returns once the recorder has noticed what was told.
    private func hear(_ seconds: Double, isKept: Bool = true, with recorder: LiveVoiceRecorder) async throws {
        let before = recorder.elapsed
        try parts.last?.hear(seconds, isKept: isKept)
        try await until { recorder.elapsed == before + seconds }
    }

    private func interrupt(_ recorder: LiveVoiceRecorder) async throws {
        post(.began)
        try await until { recorder.phase == .paused }
    }

    private func endInterruption() {
        post(.ended, options: .shouldResume)
    }

    private func post(_ type: AVAudioSession.InterruptionType, options: AVAudioSession.InterruptionOptions = []) {
        notices.post(name: AVAudioSession.interruptionNotification, object: nil, userInfo: [
            AVAudioSessionInterruptionTypeKey: type.rawValue, AVAudioSessionInterruptionOptionKey: options.rawValue,
        ])
    }

    private func until(_ isDone: () -> Bool) async throws {
        while !isDone() { try await Task.sleep(for: .milliseconds(1)) }
    }

    /// Long enough for anything that was going to happen.
    private func settle() async throws {
        try await Task.sleep(for: .milliseconds(100))
    }
}
