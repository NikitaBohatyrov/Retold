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
            String(localized: "The speech model isn't here yet. The recording is safe. Go online and try again.")
        case DomainError.speechModelNotReady:
            String(localized: "The speech model couldn't be set up. The recording is safe, so you can try again.")
        case DomainError.languageNotSupported:
            String(localized: "Retold can't write that language down yet. The recording is safe.")
        case DomainError.nothingHeard:
            String(localized: "No speech was found in this recording.")
        case DomainError.diskFull:
            String(localized: "There isn't enough free space. Make some room and try again. Nothing you told is lost.")
        case DomainError.notSaved:
            String(localized: "This recording couldn't be saved completely. The sound is safe, so you can try again.")
        case DomainError.deviceLocked:
            String(localized: "The iPhone was locked. This goes on when Retold is open again.")
        case DomainError.interrupted:
            String(localized: "Writing this down was interrupted. The sound is safe, so you can try again.")
        case DomainError.notPlayed:
            String(localized: "This recording couldn't be played. Try again.")
        case DomainError.notFound:
            String(localized: "This recording's sound is missing.")
        case WritingError.notConnected:
            String(localized: "Retold writes with AI Connect by TensorPass. Sign in there to write your book.")
        case WritingError.outOfCredit:
            String(localized: """
            Your TensorPass account has no plan, or its plan is used up for now. You can choose one in AI Connect.
            """)
        case WritingError.failed(let reason):
            String(localized: "The writing stopped: \(reason)")
        case WritingError.busy:
            String(localized: """
            Your TensorPass account has reached its limit for now, or TensorPass is busy. Wait a little.
            """)
        case WritingError.offline:
            String(localized: "Your AI can't be reached. Check that this phone is online.")
        case WritingError.unfinished:
            String(localized: "This was more than your AI could write in one go.")
        case WritingError.interrupted:
            String(localized: "Your AI's answer was cut off on its way.")
        case WritingError.pageNotOpened:
            String(localized: """
            The part of Retold that talks to your AI didn't open. If it doesn't open again, close Retold and reopen it.
            """)
        case WritingError.stopped:
            String(localized: "You stopped the writing.")
        // The system's own words name files and codes that mean nothing to a reader.
        case _ where DomainError(self, otherwise: .notSaved) == .diskFull:
            DomainError.diskFull.explanation
        default:
            String(localized: "Something in Retold didn't work. If it happens again, close Retold and reopen it.")
        }
    }
}
