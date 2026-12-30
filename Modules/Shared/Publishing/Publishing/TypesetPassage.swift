import UIKit

/// A passage broken into lines. The page layout counts these lines and the page draws the same ones.
nonisolated final class TypesetPassage {
    private let storage: NSTextStorage
    private let layout = NSLayoutManager()
    /// The glyphs of each line.
    private let lines: [NSRange]
    private let lineHeight: CGFloat

    init(_ passage: PassageText, style: PageStyle, color: UIColor = .black) {
        storage = NSTextStorage(attributedString: passage.attributed(style: style, color: color))
        lineHeight = style.lineHeight
        let container = NSTextContainer(size: CGSize(width: style.textWidth, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        var found: [NSRange] = []
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, glyphs, _ in
            found.append(glyphs)
        }
        lines = found
    }

    var lineCount: Int { lines.count }

    func text(of range: Range<Int>) -> String {
        let characters = layout.characterRange(forGlyphRange: glyphs(of: range), actualGlyphRange: nil)
        return (storage.string as NSString).substring(with: characters)
    }

    /// Where a line starts in the passage's text.
    func character(of line: Int) -> Int {
        layout.characterIndexForGlyph(at: lines[line].location)
    }

    /// Draws some of the lines with the first of them at the top of the current context.
    func draw(_ range: Range<Int>) {
        layout.drawGlyphs(forGlyphRange: glyphs(of: range), at: CGPoint(
            x: 0, y: -CGFloat(range.lowerBound) * lineHeight
        ))
    }

    private func glyphs(of range: Range<Int>) -> NSRange {
        lines[range].reduce(lines[range.lowerBound]) { NSUnionRange($0, $1) }
    }
}
