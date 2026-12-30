import Foundation

/// The failures of recording, reading and keeping stories that the app explains to the reader. A recording keeps its
/// last one, so the raw values are written to disk.
public enum DomainError: String, Error, Codable, Sendable {
    case notFound
    case microphoneDenied
    case recordingFailed
    case languageNotSupported
    case transcriptionFailed
    case speechModelMissing
    /// The model is downloaded, but it couldn't be loaded.
    case speechModelNotReady
    case nothingHeard
    case diskFull
    case notSaved
    case deviceLocked
    /// Work was cut off more than once, most likely because the app was closed.
    case interrupted
    case notPlayed

    /// The failure to explain for any error. `fallback` stands for the ones that say nothing to a reader.
    public init(_ error: any Error, otherwise fallback: DomainError) {
        if let known = error as? DomainError {
            self = known
        } else {
            self = Self.isOutOfSpace(error as NSError) ? .diskFull : fallback
        }
    }

    /// Whether trying again later can help without the reader doing anything about the recording itself.
    public var isPassing: Bool {
        [.speechModelMissing, .speechModelNotReady, .diskFull, .notSaved, .deviceLocked].contains(self)
    }

    /// A full disk shows up as a different error in each layer, often wrapped in another one.
    private static func isOutOfSpace(_ error: NSError) -> Bool {
        switch (error.domain, error.code) {
        case (NSCocoaErrorDomain, NSFileWriteOutOfSpaceError), (NSPOSIXErrorDomain, Int(ENOSPC)): true
        default: error.underlyingErrors.contains { isOutOfSpace($0 as NSError) }
        }
    }
}
