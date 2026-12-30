import DesignSystem
import SwiftUI

/// The AI account that writes the book. It can wait until there is a book to write.
struct AIChoice: View {
    let coordinator: OnboardingCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            if coordinator.isAIConnected() {
                Label("Connected to TensorPass", systemImage: "checkmark.circle.fill")
            } else {
                Button("Set up AI Connect") { coordinator.isConnecting = true }
                    .buttonStyle(.bordered).controlSize(.large)
                Text("You can also do this when you make your first book.").font(.footnote).foregroundStyle(.secondary)
            }
            SpeechStatus(speech: coordinator.speech)
        }
    }
}
