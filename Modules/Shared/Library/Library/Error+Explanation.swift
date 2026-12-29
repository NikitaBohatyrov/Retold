import Domain
import Foundation

/// What went wrong and what to do about it, in the reader's words.
extension Error {
    public var explanation: String {
        switch self as any Error {
        case DomainError.microphoneDenied:
            String(localized: "Retold can't use the microphone. Allow it in Settings, under Retold.")
        case DomainError.recordingFailed:
            String(localized: "The recording stopped. Check that no other app is using the microphone.")
        case DomainError.transcriptionFailed:
            String(localized: """
            This recording couldn't be written down. It is safe. Check that you're online, since the first \
            transcription in a language downloads its speech model.
            """)
        case DomainError.languageNotSupported:
            String(localized: "This iPhone can't transcribe that language yet. The recording is safe.")
        case DomainError.nothingHeard:
            String(localized: "No speech was found in this recording.")
        case DomainError.notFound:
            String(localized: "This recording's sound is missing.")
        case WritingError.notConnected:
            String(localized: "Connect an AI account to write your book.")
        case WritingError.outOfCredit:
            String(localized: "Your AI account has no credit left. Add some, or connect another account.")
        case WritingError.failed(let reason):
            String(localized: "The writing stopped: \(reason)")
        default:
            localizedDescription
        }
    }
}
