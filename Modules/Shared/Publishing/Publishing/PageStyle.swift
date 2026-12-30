import UIKit

/// The size of a page and its type.
public nonisolated struct PageStyle: Equatable, Sendable {
    public var size: CGSize
    public var margins: UIEdgeInsets
    public var fontSize: CGFloat
    /// Print has white paper and nothing to tap.
    public var isPrint: Bool

    /// A5 at 72 points to the inch.
    public static let print = PageStyle(
        size: CGSize(width: 419.53, height: 595.28), margins: UIEdgeInsets(top: 54, left: 54, bottom: 60, right: 54),
        fontSize: 11, isPrint: true
    )

    /// A page that fills the screen, with text as large as the reader set it and lines no longer than a book's.
    /// Text stays clear of the safe area on the left and right.
    public static func screen(size: CGSize, safeArea: UIEdgeInsets, bodySize: CGFloat) -> PageStyle {
        let measure = bodySize * 34
        let side = max(28, (size.width - measure) / 2)
        // The stitch hangs 16 points out of the text.
        let inset = (left: safeArea.left + 20, right: safeArea.right + 20)
        return PageStyle(
            size: size,
            margins: UIEdgeInsets(
                top: safeArea.top + 56, left: max(side, inset.left), bottom: safeArea.bottom + 44,
                right: max(side, inset.right)
            ),
            fontSize: bodySize, isPrint: false
        )
    }

    /// The page across the spine, with the margins the other way round.
    public var facing: PageStyle {
        var page = self
        page.margins.left = margins.right
        page.margins.right = margins.left
        return page
    }

    var textWidth: CGFloat { max(1, size.width - margins.left - margins.right) }
    var textHeight: CGFloat { max(1, size.height - margins.top - margins.bottom) }
    var lineSpacing: CGFloat { fontSize * 0.38 }
    var font: UIFont { Self.serif(fontSize) }
    var headingFont: UIFont { Self.serif(min(fontSize * 1.75, textHeight * 0.16)) }
    var lineHeight: CGFloat { font.lineHeight + lineSpacing }
    /// The white space above a chapter's title.
    var headingTop: CGFloat { textHeight * 0.12 }
    var headingBottom: CGFloat { fontSize * 2 }

    private static func serif(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size)
        return base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? base
    }
}
