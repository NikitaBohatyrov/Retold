import Domain
import Foundation

/// How the AI page answers a task: the text, or why it failed. The codes are the SDK's `WALLET_FAILURE_CODES`, and two
/// of the page's own: `cancelled` and `not_connected`.
nonisolated struct AITaskReply: Decodable {
    let ok: Bool
    var text: String?
    /// False when the task ran out of steps before the AI could say it was done.
    var finished: Bool?
    var code: String?
    var message: String?

    func answer() throws -> String {
        if ok {
            guard finished != false else { throw WritingError.unfinished }
            return text ?? ""
        }
        switch code {
        case "cancelled": throw CancellationError()
        case "not_connected", "site_not_connected", "account_signed_out", "account_key_invalid", "account_removed",
             "no_account":
            throw WritingError.notConnected
        case "account_no_credit", "free_used", "free_week_used", "plan_inactive", "plan_budget_spent":
            throw WritingError.outOfCredit
        case "account_limit", "provider_down", "free_busy", "site_busy", "site_daily_limit": throw WritingError.busy
        case "provider_unreachable": throw WritingError.offline
        case "answer_interrupted": throw WritingError.interrupted
        default: throw WritingError.failed(message ?? "The AI could not answer")
        }
    }
}
