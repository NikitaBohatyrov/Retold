import SafariServices
import SwiftUI

/// The page on which TensorPass sells its plans.
struct PaymentPage: Identifiable {
    let url: URL

    var id: URL { url }

    init?(_ url: URL) {
        guard url.scheme == "https" else { return nil }
        self.url = url
    }
}

extension View {
    /// Shows the payment page over this view. It is Safari's own view, which Retold cannot look into, so a card number
    /// stays between the reader and TensorPass.
    func payment(for assistant: AIConnectAssistant) -> some View {
        @Bindable var assistant = assistant
        return sheet(item: $assistant.paymentPage, onDismiss: assistant.leavePayment) { page in
            SafariPage(url: page.url).ignoresSafeArea()
        }
    }
}

private struct SafariPage: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
