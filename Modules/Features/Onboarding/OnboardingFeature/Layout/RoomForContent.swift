import SwiftUI

/// Gives its content at least this height, and more when the reader's text size needs it.
struct RoomForContent: Layout {
    let atLeast: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Asked without a height, text says how tall it is with every line shown.
        let needed = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
        return CGSize(
            width: proposal.width ?? needed.map(\.width).max() ?? 0,
            height: max(atLeast, needed.map(\.height).max() ?? 0)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(
                at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: ProposedViewSize(bounds.size)
            )
        }
    }
}
