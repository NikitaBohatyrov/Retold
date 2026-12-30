import AVFoundation

/// What this device gives a recorder, so that a test can play phone calls and full disks.
@MainActor
struct RecordingDevice {
    var isMicrophoneAllowed: () async -> Bool
    var hasRoom: (_ folder: URL) -> Bool
    var takeMicrophone: () throws -> Void
    var returnMicrophone: () -> Void
    var makePart: (URL) throws -> any PartRecorder
    var notices: NotificationCenter = .default
    /// How long a phone may ring. What interrupts for longer was a call, and the teller may not be ready to go on.
    var ringing: Duration = .seconds(45)
    /// The time between two readings of the recorder.
    var pace: Duration = .milliseconds(80)

    static let live = RecordingDevice(
        isMicrophoneAllowed: { await AVAudioApplication.requestRecordPermission() },
        // More than an hour of sound, so that a story doesn't end soon after it began.
        hasRoom: { FreeSpace.bytes(at: $0).map { $0 > 50_000_000 } ?? true },
        takeMicrophone: {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true)
        },
        returnMicrophone: {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        },
        makePart: { try LivePartRecorder(url: $0) }
    )
}
