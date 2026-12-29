import Foundation

/// The failures of recording, reading and keeping stories that the app explains to the reader.
public enum DomainError: Error, Equatable, Sendable {
    case notFound
    case microphoneDenied
    case recordingFailed
    case languageNotSupported
    case transcriptionFailed
    case speechModelMissing
    case nothingHeard
}
