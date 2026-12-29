import DesignSystem
import SwiftUI

/// Something to know about a draft that its pages do not show.
struct DraftNote<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        ViewThatFits(in: .vertical) {
            card
            ScrollView { card }.scrollIndicatorsFlash(onAppear: true)
        }
        .frame(maxWidth: 520, maxHeight: height == .compact ? 130 : 300)
        .fixedSize(horizontal: false, vertical: true)
        .glassEffect(in: .rect(cornerRadius: 24))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title).font(.system(.headline, design: .serif)).accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
    }
}
