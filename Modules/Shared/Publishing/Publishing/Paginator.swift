import Domain
import UIKit

/// Lays a book out in pages of one style. Screen and print use the same rules, so a book reads the same in both.
public nonisolated struct Paginator: Sendable {
    private let style: PageStyle

    public init(style: PageStyle) {
        self.style = style
    }

    /// In a spread, the cover and the title page are on the right, as in a bound book.
    @concurrent
    public func pages(of book: Book, asSpread: Bool = false) async -> [BookPage] {
        layOut(book, asSpread: asSpread)
    }

    func layOut(_ book: Book, asSpread: Bool = false) -> [BookPage] {
        var contents: [BookPage.Content] = asSpread ? [.outside, .cover, .blank, .title] : [.cover, .title]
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
            let text = PassageText(passage.text, opensChapter: index == 0)
            let typeset = TypesetPassage(text, style: style)
            var start = 0
            while start < typeset.lineCount {
                if linesLeft < 2, !blocks.isEmpty { turnPage() }
                var end = min(typeset.lineCount, start + linesLeft)
                // A last line never stands alone at the top of a page.
                if typeset.lineCount - end == 1, end - start > 2 { end -= 1 }
                let range = start..<end
                blocks.append(BookPage.Block(
                    passageID: passage.id, text: typeset.text(of: range), passage: text, lines: range
                ))
                linesLeft -= range.count
                start = range.upperBound
                if start < typeset.lineCount { turnPage() }
            }
        }
        if !blocks.isEmpty { turnPage() }
        return pages
    }

    private func lines(in height: CGFloat) -> Int {
        max(2, Int(height / style.lineHeight))
    }

    private func headingHeight(_ title: String) -> CGFloat {
        let bounds = (title as NSString).boundingRect(
            with: CGSize(width: style.textWidth, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin,
            attributes: [.font: style.headingFont], context: nil
        )
        return style.headingTop + bounds.height + style.headingBottom
    }
}
