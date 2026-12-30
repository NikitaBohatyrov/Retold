import Domain
import Foundation
import WebKit

/// Receives the page's messages without keeping the assistant alive: the web view's configuration holds its handlers
/// strongly.
final class ScriptBridge: NSObject, WKScriptMessageHandlerWithReply {
    private weak var owner: AIConnectAssistant?

    init(owner: AIConnectAssistant) {
        self.owner = owner
    }

    func userContentController(
        _ controller: WKUserContentController, didReceive message: WKScriptMessage
    ) async -> (Any?, String?) {
        // A sign-in window shares these handlers, and so would any page that took the place of ours.
        guard let owner, message.webView === owner.webView, message.frameInfo.isMainFrame,
              LoopbackServer.isOrigin(message.frameInfo.securityOrigin),
              let body = message.body as? [String: Any] else {
            return (nil, "Retold is not available")
        }
        if message.name == "retoldEvent" {
            owner.received(body)
            return ("", nil)
        }
        do {
            return (try await owner.callTool(body), nil)
        } catch .badArguments(let reason), .failed(let reason) {
            return (nil, reason)
        } catch {
            return (nil, "Retold is not available")
        }
    }
}

extension AIConnectAssistant {
    fileprivate func received(_ event: [String: Any]) {
        if event["kind"] as? String == "stopTool", let call = event["call"] as? String { return stopTool(call) }
        if event["kind"] as? String == "pay" {
            paymentPage = (event["page"] as? String).flatMap(URL.init(string:)).flatMap(PaymentPage.init)
            return
        }
        guard event["kind"] as? String == "state",
              let data = try? JSONSerialization.data(withJSONObject: event),
              let state = try? JSONDecoder().decode(AIConnection.self, from: data) else { return }
        connection = state
    }
}
