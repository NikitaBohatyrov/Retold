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
            case .missing(let megabytes):
                Text("Needs a \(megabytes) MB speech model. It downloads while you look around, best on Wi‑Fi.")
            case .preparing(let share):
                ProgressView(value: share) {
                    share < 1 ? Text("Downloading the speech model") : Text("Getting the speech model ready")
                }
            case .ready: Label("Ready to listen", systemImage: "checkmark")
            case .failed(let failure):
                RowOrColumn {
                    Text(verbatim: SpeechSetup.explanation(of: failure))
                    Button("Try again") { Task { await speech.prepare() } }.buttonStyle(.bordered)
                }
            }
        }
        .font(.footnote).foregroundStyle(.secondary)
    }
}
