import SwiftUI

/// The page where the reader connects an account, with the provider's sign-in window over it while it is open.
struct ConnectAIPage: View {
    let assistant: AIConnectAssistant

    var body: some View {
        ZStack {
            HostedWebView(webView: assistant.webView)
            if let window = assistant.signInWindow {
                HostedWebView(webView: window).background(.background)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .toolbar {
            if assistant.signInWindow != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back", systemImage: "chevron.backward", action: assistant.leaveSignIn)
                }
            }
        }
        // The sheet can also be swiped away.
        .onDisappear(perform: assistant.leaveSignIn)
    }
}
