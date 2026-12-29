import Foundation

/// Why the AI could not finish a piece of writing.
public enum WritingError: Error, Equatable, Sendable {
    /// No account is connected, or it no longer lets the app in: the app opens "Connect your AI".
    case notConnected
    /// The account has no credit, plan or free answers left.
    case outOfCredit
    /// The account reached its limit for now, or its provider has trouble. It works again later.
    case busy
    /// The AI could not be reached.
    case offline
    /// The AI had no steps left before it said it was done. What it did until then holds, and it can go on from there.
    case unfinished
    /// The AI's answer was cut off on its way. What it did until then holds, as with `unfinished`.
    case interrupted
    /// The part of the app that talks to the AI could not be opened.
    case pageNotOpened
    /// The reader stopped it.
    case stopped
    case failed(String)
    /// A tool call the AI can correct itself. The message goes back to the AI, never to the reader.
    case badArguments(String)

    /// Whether the AI can go on from what it has done.
    var leavesWork: Bool { self == .unfinished || self == .interrupted }

    init(_ error: any Error) {
        self = switch error {
        case let error as WritingError: error
        case is CancellationError: .stopped
        default: .failed(error.localizedDescription)
        }
    }
}
