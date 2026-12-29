import DesignSystem
import SwiftUI

/// The speech model's download, above the recordings that need it.
struct SpeechDownloadRow: View {
    enum State: Equatable {
        case running(Double)
        case failed
    }

    let state: State
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            switch state {
            case .running(let share):
                ProgressView(value: share) { Text("Downloading the speech model") }
            case .failed:
                Text("""
                The speech model couldn't be downloaded. You can record already, and your stories are written down \
                once it is here.
                """)
                Button("Try again", action: onRetry).buttonStyle(.bordered)
            }
        }
        .font(.subheadline).foregroundStyle(.secondary)
        .padding(.vertical, Spacing.xs)
    }
}
