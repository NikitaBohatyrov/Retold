import Foundation

/// Why the AI could not finish a piece of writing.
nonisolated enum WritingError: Error, Equatable, Sendable {
    /// No account is connected yet: the app opens "Connect your AI".
    case notConnected
    /// The account has no credit or free answers left.
    case outOfCredit
    case failed(String)
    /// A tool call the AI can correct itself. The message goes back to the AI, never to the reader.
    case badArguments(String)
}
