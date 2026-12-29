import DesignSystem
import SwiftUI

/// Says that a draft is not all of what was asked, why, and what can be done about it.
struct UnfinishedNote: View {
    let text: String
    /// Set when the account is what the rest waits for.
    let onConnect: (() -> Void)?

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(maxWidth: 520, maxHeight: 300)
        .fixedSize(horizontal: false, vertical: true)
        .glassEffect(in: .rect(cornerRadius: 24))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Not all of it is written").font(.system(.headline, design: .serif))
                .accessibilityAddTraits(.isHeader)
            Text(text).font(.callout)
            if let onConnect {
                Button("Your AI account", systemImage: "sparkles", action: onConnect).font(.callout)
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
    }
}
