import DesignSystem
import SwiftUI

/// Spoken words on one side, a written page on the other.
struct PagesDemo: View {
    var body: some View {
        VStack(spacing: Spacing.m) {
            Text("“\(SampleTelling.spoken)”").font(.callout).italic().foregroundStyle(.secondary)
            Image(systemName: "arrow.down").foregroundStyle(Color.thread)
            SamplePage(title: SampleTelling.chapter, text: SampleTelling.faithful.text)
        }
        .accessibilityHidden(true)
    }
}
