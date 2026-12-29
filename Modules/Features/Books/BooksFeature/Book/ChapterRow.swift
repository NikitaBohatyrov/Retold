import DesignSystem
import Domain
import SwiftUI

/// A chapter with its opening lines and the menu that retells it.
struct ChapterRow: View {
    let act: Act
    let onRetell: (Tone) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(act.title).font(.system(.title3, design: .serif))
                Text(act.passages.first?.text ?? "").font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Menu("Retell this chapter", systemImage: "quote.bubble") {
                ForEach(Tone.allCases) { tone in
                    Button(tone.name) { onRetell(tone) }
                }
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
        }
        .padding(.vertical, Spacing.xxs)
    }
}
