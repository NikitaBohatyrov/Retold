import DesignSystem
import SwiftUI

/// Side by side, or one above the other where the text is too large for that.
struct RowOrColumn<Content: View>: View {
    var alignment = HorizontalAlignment.leading
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { content }
            VStack(alignment: alignment, spacing: Spacing.xs) { content }
        }
    }
}
