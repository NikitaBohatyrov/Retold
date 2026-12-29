import AVFoundation

/// Records one part of a story into a file.
@MainActor
protocol PartRecorder: AnyObject {
    var url: URL { get }
    var isRecording: Bool { get }
    /// How long it has recorded. One that was stopped says 0.
    var seconds: Double { get }
    /// How loud it is now, 0 to 1.
    var loudness: Double { get }
    /// Tells when it can't keep what it hears.
    var failures: AsyncStream<Void> { get }

    func record() -> Bool
    func stop()
}

final class LivePartRecorder: PartRecorder {
    /// AAC, which with an `.aac` file becomes a stream that is readable up to its last packet at any moment.
    nonisolated static let settings: [String: any Sendable] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 64_000,
    ]

    private let recorder: AVAudioRecorder
    private let failure = RecorderFailure()

    init(url: URL) throws {
        recorder = try AVAudioRecorder(url: url, settings: Self.settings)
        recorder.isMeteringEnabled = true
        recorder.delegate = failure
    }

    var url: URL { recorder.url }
    var isRecording: Bool { recorder.isRecording }
    var seconds: Double { recorder.currentTime }
    var failures: AsyncStream<Void> { failure.reports }

    var loudness: Double {
        recorder.updateMeters()
        return pow(10, Double(recorder.averagePower(forChannel: 0)) / 40)
    }

    func record() -> Bool { recorder.record() }
    func stop() { recorder.stop() }
}
