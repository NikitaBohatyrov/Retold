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
        case DomainError.notFound:
            String(localized: "This recording's sound is missing.")
        case WritingError.notConnected:
            String(localized: "Connect an AI account to write your book.")
        case WritingError.outOfCredit:
            String(localized: "Your AI account has no credit left. Add some, or connect another account.")
        case WritingError.failed(let reason):
            String(localized: "The writing stopped: \(reason)")
        case WritingError.busy:
            String(localized: "Your AI account has reached its limit for now, or its provider is busy. Wait a little.")
        case WritingError.offline:
            String(localized: "Your AI can't be reached. Check that this phone is online.")
        case WritingError.unfinished:
            String(localized: "This was more than your AI could write in one go.")
        case WritingError.stopped:
            String(localized: "You stopped the writing.")
        default:
            localizedDescription
        }
    }
}
