import SwiftUI

/// "AI Connect", as a screen of its own: signing in to TensorPass and its plans.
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
        ConnectAIPage(assistant: assistant)
            .opacity(hasFailed ? 0 : 1)
            .overlay { if hasFailed { AIPageFailure { attempt += 1 } } }
            .payment(for: assistant)
            .navigationTitle("AI Connect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") {
                        assistant.leaveSignIn()
                        onDone()
                    }
                }
            }
            // A new attempt, and a page iOS ended while the reader was away, both load the page again.
            .task(id: [attempt, assistant.pageLosses]) { await load() }
    }

    private func load() async {
        do {
            try await assistant.start()
            // A page that was loaded long ago may have lost the address a sign-in comes back to.
            try await assistant.serve()
            hasFailed = false
        } catch {
            hasFailed = !Task.isCancelled
        }
    }
}
