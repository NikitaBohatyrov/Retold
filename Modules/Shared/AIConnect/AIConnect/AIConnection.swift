import Foundation

/// What the AI page says of the reader's account.
public nonisolated struct AIConnection: Equatable, Sendable, Decodable {
    public var status: String
    public var canAnswer: Bool
    public var provider: String?
    public var isFree: Bool
    public var message: String?

    static let unknown = AIConnection(status: "checking", canAnswer: false, provider: nil, isFree: false, message: nil)
}
