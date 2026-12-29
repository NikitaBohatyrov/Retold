import Domain
import Foundation

/// How the AI page answers a task: the text, or why it failed.
nonisolated struct AITaskReply: Decodable {
    let ok: Bool
    var text: String?
    var code: String?
    var message: String?

    func answer() throws -> String {
        if ok { return text ?? "" }
        switch code {
        case "cancelled": throw CancellationError()
        case "not_connected", "site_not_connected", "signed_out": throw WritingError.notConnected
        case "account_no_credit", "free_used", "free_week_used": throw WritingError.outOfCredit
        default: throw WritingError.failed(message ?? "The AI could not answer")
        }
    }
}
