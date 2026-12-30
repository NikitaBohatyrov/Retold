import SwiftUI

/// The AI page did not load, which has nothing to do with the reader's connection.
struct AIPageFailure: View {
    let onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("This page didn't open", systemImage: "exclamationmark.triangle")
        } description: {
            Text("It is part of Retold and needs no connection. If it doesn't open again, close Retold and reopen it.")
        } actions: {
            Button("Try again", action: onRetry).buttonStyle(.borderedProminent)
        }
    }
}
