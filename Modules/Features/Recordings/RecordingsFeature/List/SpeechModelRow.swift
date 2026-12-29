import DesignSystem
import SwiftUI

/// Where the speech model stands, above the recordings that need it. Recording never has to wait for it.
struct SpeechModelRow: View {
    enum State: Equatable {
        case missing(megabytes: Int?)
        case downloading(Double)
        /// Downloaded, and being fitted to the device.
        case settingUp
        case failed

        init(share: Double) {
            self = share < 1 ? .downloading(share) : .settingUp
        }
    }

    let state: State
    let onDownload: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            switch state {
            case .missing(let megabytes):
                Text("""
                A speech model writes your stories down, and it isn't here yet. You can record already, and your \
                stories are written down once it is.
                """)
                Button(megabytes.map { "Download \($0) MB" } ?? "Download", action: onDownload)
                    .buttonStyle(.bordered).foregroundStyle(.tint)
            case .downloading(let share):
                ProgressView(value: share) { Text("Downloading the speech model") }
                Text("You can record already. Your stories are written down once it is here.").font(.footnote)
            case .settingUp:
                Label { Text("Getting the speech model ready") } icon: { ProgressView() }
                Text("This happens once and can take a minute or more. You can record already.").font(.footnote)
            case .failed:
                Text("""
                The speech model couldn't be downloaded or set up. You can record already, and your stories are \
                written down once it is here.
                """)
                Button("Try again", action: onDownload)
                    .buttonStyle(.bordered).foregroundStyle(.tint)
            }
        }
        .font(.subheadline).foregroundStyle(.secondary)
        .padding(.vertical, Spacing.xs)
    }
}
