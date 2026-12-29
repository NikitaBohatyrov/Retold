import DesignSystem
import Library
import SwiftUI

/// Where the speech model's download stands. Nobody has to wait for it.
struct SpeechStatus: View {
    let speech: SpeechSetup

    var body: some View {
        Group {
            switch speech.phase {
            case .checking: Text(verbatim: " ")
            case .missing(let megabytes?):
                Text("Needs a \(megabytes) MB speech model. It downloads while you look around, best on Wi‑Fi.")
            case .missing(nil): Text("Needs Apple's speech model. It downloads while you look around.")
            case .preparing(let share):
                ProgressView(value: share) { Text("Downloading the speech model") }
            case .ready: Label("Ready to listen", systemImage: "checkmark")
            case .failed:
                RowOrColumn {
                    Text("The speech model couldn't be downloaded.")
                    Button("Try again") { Task { await speech.prepare() } }.buttonStyle(.bordered)
                }
            }
        }
        .font(.footnote).foregroundStyle(.secondary)
    }
}
