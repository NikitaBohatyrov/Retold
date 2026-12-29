import Domain
import UIKit

/// Lays a book out in pages of one style. Screen and print use the same rules, so a book reads the same in both.
public nonisolated struct Paginator: Sendable {
    private let style: PageStyle

    public init(style: PageStyle) {
        self.style = style
    }

    /// In a spread, blanks keep the cover and the title page on the right, as in a bound book.
    @concurrent
    public func pages(of book: Book, asSpread: Bool = false) async -> [BookPage] {
        layOut(book, asSpread: asSpread)
    }

    func layOut(_ book: Book, asSpread: Bool = false) -> [BookPage] {
        var contents: [BookPage.Content] = asSpread ? [.blank, .cover, .blank, .title] : [.cover, .title]
        for act in book.acts where !act.passages.isEmpty {
            contents += pages(of: act)
        }
        if asSpread, !contents.count.isMultiple(of: 2) { contents.append(.blank) }
        var number = 0
        return contents.enumerated().map { index, content in
            guard case .text = content else { return BookPage(id: index, content: content, number: nil) }
            number += 1
            return BookPage(id: index, content: content, number: number)
        }
    }

    private func pages(of act: Act) -> [BookPage.Content] {
        var pages: [BookPage.Content] = []
        var blocks: [BookPage.Block] = []
        var chapter: String? = act.title
        var linesLeft = lines(in: style.textHeight - headingHeight(act.title))

        func turnPage() {
            pages.append(.text(chapter: chapter, blocks: blocks))
            blocks = []
            chapter = nil
            linesLeft = lines(in: style.textHeight)
        }

        for (index, passage) in act.passages.enumerated() {
            var rest = Self.typeset(passage.text, opensChapter: index == 0)
            while !rest.isEmpty {
                if linesLeft < 2, !blocks.isEmpty { turnPage() }
                let (part, used, remainder) = split(rest, after: linesLeft)
                blocks.append(BookPage.Block(passageID: passage.id, text: part))
                linesLeft -= used
                rest = remainder
                if !rest.isEmpty { turnPage() }
            }
        }
        if !blocks.isEmpty { turnPage() }
        return pages
    }

    /// Paragraphs open with an indent, except the first of a chapter.
    static func typeset(_ text: String, opensChapter: Bool) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .enumerated()
            .map { index, paragraph in opensChapter && index == 0 ? paragraph : "\u{2003}" + paragraph }
            .joined(separator: "\n")
    }

    /// One line stays free, so a line that SwiftUI breaks differently still fits on the page.
    private func lines(in height: CGFloat) -> Int {
        max(2, Int(height / style.lineHeight) - 1)
    }

    private func headingHeight(_ title: String) -> CGFloat {
        let bounds = (title as NSString).boundingRect(
            with: CGSize(width: style.textWidth, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin,
            attributes: [.font: style.headingFont], context: nil
        )
        return style.headingTop + bounds.height + style.headingBottom
    }

    private func split(_ text: String, after limit: Int) -> (part: String, lines: Int, rest: String) {
        let storage = NSTextStorage(string: text, attributes: [.font: style.font])
        let layout = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: style.textWidth, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)

        var count = 0
        var cut: Int?
        layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, glyphs, stop in
            if count == limit {
                cut = layout.characterIndexForGlyph(at: glyphs.location)
                stop.pointee = true
            } else {
                count += 1
            }
        }
        guard let cut else { return (text, count, "") }
        let whole = text as NSString
        return (whole.substring(to: cut).trimmingCharacters(in: .newlines), count, whole.substring(from: cut))
    }
}
