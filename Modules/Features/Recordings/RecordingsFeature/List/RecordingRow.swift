import DesignSystem
import Domain
import SwiftUI

/// A recording as the list shows it.
struct RecordingRow: View {
    struct Model: Identifiable, Equatable {
        let id: Recording.ID
        let title: String
        let summary: String
        let day: String
        let length: String
        let spokenLength: String
        let bookCount: Int
        let isWorking: Bool
        let failure: String?
    }

    let row: Model
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(row.title).font(.system(.title3, design: .serif)).foregroundStyle(.primary)
            if row.isWorking {
                Label { Text("Listening to it…") } icon: { ProgressView() }
                    .font(.subheadline).foregroundStyle(.secondary)
            } else if let failure = row.failure {
                Text(failure).font(.subheadline).foregroundStyle(.secondary)
                Button("Try again", action: onRetry).buttonStyle(.bordered)
            } else if !row.summary.isEmpty {
                Text(row.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            HStack(spacing: Spacing.s) {
                Text(row.day)
                Label(row.length, systemImage: "waveform").foregroundStyle(Color.thread)
                    .accessibilityLabel(row.spokenLength)
                if row.bookCount > 0 {
                    Label("In ^[\(row.bookCount) book](inflect: true)", systemImage: "book.closed")
                }
            }
            .font(.footnote).foregroundStyle(.secondary)
            .labelIconToTitleSpacing(Spacing.xxs)
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: row.failure == nil ? .combine : .contain)
        .accessibilityAddTraits(.isButton)
    }
}
