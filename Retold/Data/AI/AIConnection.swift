import Foundation

/// What the AI page says of the reader's account.
nonisolated struct AIConnection: Equatable, Sendable, Decodable {
    var status: String
    var canAnswer: Bool
    var provider: String?
    var isFree: Bool
    var message: String?

    static let unknown = AIConnection(status: "checking", canAnswer: false, provider: nil, isFree: false, message: nil)
}
