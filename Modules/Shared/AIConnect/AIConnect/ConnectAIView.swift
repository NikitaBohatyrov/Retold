import SwiftUI

/// "Connect your AI": the AI page itself, with the provider's sign-in window over it while it is open.
public struct ConnectAIView: View {
    let assistant: AIConnectAssistant
    let onDone: () -> Void
    @State private var error: String?

    public init(assistant: AIConnectAssistant, onDone: @escaping () -> Void) {
        self.assistant = assistant
        self.onDone = onDone
    }

    public var body: some View {
        ZStack {
            HostedWebView(webView: assistant.webView)
            if let window = assistant.signInWindow {
                HostedWebView(webView: window).background(.background)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .navigationTitle("Your AI")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark", action: onDone) }
            if assistant.signInWindow != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back", systemImage: "chevron.backward", action: assistant.closeSignIn)
                }
            }
        }
        .task {
            do { try await assistant.start() } catch { self.error = error.localizedDescription }
        }
        .overlay {
            if let error { ContentUnavailableView("Can't open this", systemImage: "wifi.slash", description: Text(error)) }
        }
    }
}
