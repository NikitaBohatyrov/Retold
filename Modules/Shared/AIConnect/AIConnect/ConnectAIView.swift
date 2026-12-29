import SwiftUI

/// "Connect your AI": the AI page itself, with the provider's sign-in window over it while it is open.
public struct ConnectAIView: View {
    let assistant: AIConnectAssistant
    let onDone: () -> Void
    @State private var hasFailed = false
    @State private var attempt = 0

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
        .opacity(hasFailed ? 0 : 1)
        .ignoresSafeArea(edges: .bottom)
        .overlay { if hasFailed { failure } }
        .navigationTitle("Your AI")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", systemImage: "checkmark") {
                    assistant.leaveSignIn()
                    onDone()
                }
            }
            if assistant.signInWindow != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back", systemImage: "chevron.backward", action: assistant.leaveSignIn)
                }
            }
        }
        // A new attempt, and a page iOS ended while the reader was away, both load the page again.
        .task(id: [attempt, assistant.pageLosses]) { await load() }
        // The sheet can also be swiped away.
        .onDisappear(perform: assistant.leaveSignIn)
    }

    private var failure: some View {
        ContentUnavailableView {
            Label("This page didn't open", systemImage: "exclamationmark.triangle")
        } description: {
            Text("It is part of Retold and needs no connection. If it doesn't open again, close Retold and reopen it.")
        } actions: {
            Button("Try again") { attempt += 1 }.buttonStyle(.borderedProminent)
        }
    }

    private func load() async {
        do {
            try await assistant.start()
            hasFailed = false
        } catch {
            hasFailed = !Task.isCancelled
        }
    }
}
