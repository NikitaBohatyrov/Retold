import AVFoundation

/// Reports that a recorder can't keep what it hears.
final class RecorderFailure: NSObject, AVAudioRecorderDelegate {
    let reports: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation

    override init() {
        (reports, continuation) = AsyncStream.makeStream()
    }

    deinit { continuation.finish() }

    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        if !flag { continuation.yield() }
    }

    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: (any Error)?) {
        continuation.yield()
    }
}
