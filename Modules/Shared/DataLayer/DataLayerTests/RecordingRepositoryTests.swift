import AVFoundation
import Domain
import Foundation
import Testing
@testable import DataLayer

struct RecordingRepositoryTests {
    private let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private let repository: LiveRecordingRepository

    init() {
        repository = LiveRecordingRepository(root: root)
    }

    @Test func aDamagedRecordingDoesNotHideTheOthers() async throws {
        _ = try await repository.create(Recording(id: "r-good", duration: 10))
        try await damage("r-bad")

        #expect(try await repository.recordings().map(\.id) == ["r-good"])
    }

    @Test func soundWithoutItsDetailsIsFoundAsAStoryThatWasCutShort() async throws {
        try writeSound(seconds: 2, to: try await damage("r-lost"))

        let found = try #require(await repository.recordings().first)

        #expect(found.id == "r-lost")
        #expect(found.stage == .recording)
    }

    /// The file of an app that was closed in the middle of a story ends at any byte.
    @Test func aSoundFileThatWasCutOffPlaysUpToTheCut() async throws {
        let sound = try await repository.create(Recording(id: "r-cut", duration: 0))
        try writeSound(seconds: 20, to: sound)
        let whole = try Data(contentsOf: sound)
        try whole.prefix(whole.count / 2 + 7).write(to: sound)

        let length = try #require(await repository.soundLength(of: "r-cut"))

        #expect((8...12).contains(length))
        #expect(try readToTheEnd(sound) == length)
    }

    /// Each pause ends a part, and the recorder writes the next one beside it.
    @Test func theSoundOfAPausedStoryIsOneFileAgain() async throws {
        let sound = try await repository.create(Recording(id: "r-paused", duration: 0))
        for seconds in [6, 3, 4] { try writeSound(seconds: seconds, to: SoundParts.next(after: sound)) }

        let length = try #require(await repository.soundLength(of: "r-paused"))

        #expect((13...13.5).contains(length))
        #expect(try readToTheEnd(sound) == length)
        #expect(try FileManager.default.contentsOfDirectory(atPath: sound.deletingLastPathComponent().path).sorted()
            == ["audio.aac", "recording.json"])
    }

    /// A file that can't be written to stands for a disk without room.
    @Test func partsThatCannotBeJoinedStillCount() async throws {
        let sound = try await repository.create(Recording(id: "r-full", duration: 0))
        for seconds in [2, 5] { try writeSound(seconds: seconds, to: SoundParts.next(after: sound)) }
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: sound.path)

        let length = try #require(await repository.soundLength(of: "r-full"))

        #expect((7...7.5).contains(length))
        #expect(try SoundParts.parts(of: sound).count == 1)
    }

    @Test func joiningThatWasCutShortAddsNothingTwice() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let sound = root.appending(path: "audio.aac")
        try Data([1, 2, 3]).write(to: sound)
        let part = try SoundParts.next(after: sound)
        try Data([4, 5]).write(to: part)
        // The app closed after half of the part was moved.
        try Data([1, 2, 3, 4]).write(to: sound)

        try SoundParts.join(into: sound)

        #expect(try Data(contentsOf: sound) == Data([1, 2, 3, 4, 5]))
    }

    @Test func aStoryWithoutSoundHasNoLength() async throws {
        let sound = try await repository.create(Recording(id: "r-empty", duration: 0))
        #expect(await repository.soundLength(of: "r-empty") == nil)

        try Data().write(to: sound)
        #expect(await repository.soundLength(of: "r-empty") == nil)
    }

    /// The phone lost power, and the first part had not reached the disk yet.
    @Test(arguments: [0, 1]) func aFirstPartThatWasLostDoesNotTakeTheOthersWithIt(kept: Int) async throws {
        let sound = try await repository.create(Recording(id: "r-power", duration: 0))
        for seconds in [6, 4] { try writeSound(seconds: seconds, to: SoundParts.next(after: sound)) }
        try FileManager.default.removeItem(at: sound)
        try Data().write(to: sound)
        if kept > 0 { try writeSound(seconds: kept, to: sound) }

        let length = try #require(await repository.soundLength(of: "r-power"))

        #expect((Double(4 + kept)...Double(4 + kept) + 0.5).contains(length))
        #expect(try readToTheEnd(sound) == length)
    }

    @Test func aSoundOfAnEarlierVersionIsStillFound() async throws {
        let sound = try await repository.create(Recording(id: "r-old", duration: 0))
        let earlier = sound.deletingLastPathComponent().appending(path: "audio.m4a")
        try Data([1]).write(to: earlier)

        #expect(try await repository.audioURL(for: "r-old").lastPathComponent == "audio.m4a")
    }

    /// The app closed after the recording was hidden and before all of it was removed.
    @Test func aDeletionThatWasCutShortIsFinished() async throws {
        let sound = try await repository.create(Recording(id: ".deleted-one", duration: 10))

        #expect(try await repository.recordings().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: sound.deletingLastPathComponent().path))
    }

    @Test func workThatEndsLateCannotBringADeletedRecordingBack() async throws {
        let recording = Recording(id: "r-gone", duration: 10)
        try writeSound(seconds: 1, to: try await repository.create(recording))

        try await repository.delete("r-gone")

        await #expect(throws: DomainError.notFound) { try await repository.save(recording) }
        await #expect(throws: DomainError.notFound) { try await repository.audioURL(for: "r-gone") }
        #expect(try await repository.recordings().isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "Recordings").path).isEmpty)
    }

    /// Makes a recording whose details can't be read, and returns where its sound belongs.
    @discardableResult
    private func damage(_ id: String) async throws -> URL {
        let sound = try await repository.create(Recording(id: id, duration: 0))
        try Data("{".utf8).write(to: sound.deletingLastPathComponent().appending(path: "recording.json"))
        return sound
    }

    /// Decodes everything, as transcribing does, and returns the seconds there were.
    private func readToTheEnd(_ sound: URL) throws -> Double {
        let file = try AVAudioFile(forReading: sound)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 44_100))
        while file.framePosition < file.length { try file.read(into: buffer) }
        return Double(file.framePosition) / 44_100
    }

    /// Writes a quiet noise the way the recorder does.
    private func writeSound(seconds: Int, to url: URL) throws {
        let file = try AVAudioFile(forWriting: url, settings: LivePartRecorder.settings)
        for _ in 0..<seconds {
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 44_100))
            buffer.frameLength = 44_100
            for frame in 0..<44_100 { buffer.floatChannelData?[0][frame] = .random(in: -0.01...0.01) }
            try file.write(from: buffer)
        }
    }
}
