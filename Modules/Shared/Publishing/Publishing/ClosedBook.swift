import CoreGraphics

/// How large a closed book lies on the table. The reader opens it from the same size the cover page shows it at.
public nonisolated enum ClosedBook {
    public static func width(in space: CGSize) -> CGFloat {
        min(space.width * 0.78, space.height * 0.8 * CoverView.aspectRatio)
    }
}
