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
            // Nobody waits for the rest of a layout that was cancelled.
            if Task.isCancelled { break }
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
        // Long titles in large type can leave no room under them. The text then starts on the next page.
        var linesLeft = Int((style.textHeight - headingHeight(act.title)) / style.lineHeight)

        func turnPage() {
            pages.append(.text(chapter: chapter, blocks: blocks))
            blocks = []
            chapter = nil
            linesLeft = max(1, Int(style.textHeight / style.lineHeight))
        }

        if linesLeft < 2 { turnPage() }
        for (index, passage) in act.passages.enumerated() {
            if Task.isCancelled { break }
            let text = PassageText(passage.text, opensChapter: index == 0)
            let typeset = TypesetPassage(text, style: style)
            var start = 0
            while start < typeset.lineCount {
                // Three lines cannot be split without leaving one of them alone.
                let isTight = linesLeft < 2 || (linesLeft == 2 && typeset.lineCount - start == 3)
                if isTight, !blocks.isEmpty { turnPage() }
                var end = min(typeset.lineCount, start + linesLeft)
                // A last line never stands alone at the top of a page.
                if typeset.lineCount - end == 1, end - start > 2 { end -= 1 }
                let range = start..<end
                blocks.append(BookPage.Block(
                    passageID: passage.id, text: typeset.text(of: range), character: typeset.character(of: start),
                    passage: text, lines: range
                ))
                linesLeft -= range.count
                start = range.upperBound
                if start < typeset.lineCount { turnPage() }
            }
        }
        if !blocks.isEmpty { turnPage() }
        return pages
    }

    func headingHeight(_ title: String) -> CGFloat {
        let bounds = (title as NSString).boundingRect(
            with: CGSize(width: style.textWidth, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin,
            attributes: [.font: style.headingFont], context: nil
        )
        return style.headingTop + bounds.height + style.headingBottom
    }
}
