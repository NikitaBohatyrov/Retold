import Domain
import SwiftUI

/// A chat with the reader's own AI. Without an account it is "AI Connect", and turns into the chat once there is
/// one.
public struct ChatView: View {
    let assistant: AIConnectAssistant
    let setup: ChatSetup
    let onTool: ChatToolHandler
    @State private var isOpen = false
    @State private var hasFailed = false
    @State private var attempt = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(assistant: AIConnectAssistant, setup: ChatSetup, onTool: @escaping ChatToolHandler) {
        self.assistant = assistant
        self.setup = setup
        self.onTool = onTool
    }

    public var body: some View {
        content
            .task(id: Opening(
                canAnswer: assistant.connection.canAnswer, attempt: attempt, losses: assistant.pageLosses
            )) { await open() }
            .onChange(of: typeSize) { if isOpen { assistant.scaleChat() } }
            .payment(for: assistant)
            .onDisappear { assistant.closeChat(setup.id) }
    }

    @ViewBuilder private var content: some View {
        if hasFailed {
            AIPageFailure { attempt += 1 }
        } else if isOpen {
            HostedWebView(webView: assistant.webView)
        } else if needsAccount {
            ConnectAIPage(assistant: assistant)
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private struct Opening: Equatable {
        let canAnswer: Bool
        let attempt: Int
        let losses: Int
    }

    private var needsAccount: Bool {
        !assistant.connection.canAnswer && assistant.connection.status != AIConnection.unknown.status
    }

    private func open() async {
        do {
            try await assistant.start()
            guard assistant.connection.canAnswer else {
                if isOpen { assistant.closeChat(setup.id) }
                isOpen = false
                return
            }
            try await assistant.openChat(setup, onTool: onTool)
            isOpen = true
            hasFailed = false
        } catch {
            if !Task.isCancelled { hasFailed = true }
        }
    }
}
