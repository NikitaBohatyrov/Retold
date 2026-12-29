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
            String(localized: "This recording couldn't be written down. The sound is safe, so you can try again.")
        case DomainError.speechModelMissing:
            String(localized: """
            The speech model for this language isn't on this iPhone yet. The recording is safe. Go online and try \
            again.
            """)
        case DomainError.languageNotSupported:
            String(localized: "This iPhone can't transcribe that language yet. The recording is safe.")
        case DomainError.nothingHeard:
            String(localized: "No speech was found in this recording.")
        case DomainError.diskFull:
            String(localized: "There isn't enough free space. Make some room and try again. Nothing you told is lost.")
        case DomainError.notSaved:
            String(localized: "This recording couldn't be saved completely. The sound is safe, so you can try again.")
        case DomainError.deviceLocked:
            String(localized: "The iPhone was locked. This goes on when Retold is open again.")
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
