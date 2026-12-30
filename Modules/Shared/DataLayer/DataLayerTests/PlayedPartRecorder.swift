import Foundation
@testable import DataLayer

/// Writes bytes instead of sound, and stops or fails when the test says so.
@MainActor
final class PlayedPartRecorder: PartRecorder {
    let url: URL
    private(set) var isRecording = false
    private(set) var seconds = 0.0
    let loudness = 0.5
    let failures: AsyncStream<Void>
    private let failure: AsyncStream<Void>.Continuation

    init(url: URL) throws {
        self.url = url
        (failures, failure) = AsyncStream.makeStream()
        try Data().write(to: url)
    }

    func record() -> Bool {
        isRecording = true
        return true
    }

    /// Like the real one, it says 0 seconds once it was stopped.
    func stop() {
        isRecording = false
        seconds = 0
    }

    /// Time passes. On a full disk nothing is written meanwhile.
    func hear(_ seconds: Double, isKept: Bool = true) throws {
        if isKept { try Data(count: SoundParts.size(of: url).map { Int($0) + 10 } ?? 10).write(to: url) }
        self.seconds += seconds
    }

    func fail() { failure.yield() }
}
