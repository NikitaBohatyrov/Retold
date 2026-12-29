import NaturalLanguage
import UIKit

/// A passage prepared for the page: its paragraphs, and the language that decides where words may break.
public nonisolated struct PassageText: Equatable, Sendable {
    let text: String
    let opensChapter: Bool
    let language: String?

    init(_ written: String, opensChapter: Bool) {
        text = written.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        self.opensChapter = opensChapter
        language = NLLanguageRecognizer.dominantLanguage(for: text)?.rawValue
    }

    /// Set like a printed book: justified and hyphenated, with an indent where a paragraph starts except at the opening
    /// of a chapter. Columns too narrow for that keep an even word space instead.
    func attributed(style: PageStyle, color: UIColor = .black) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = style.lineHeight
        paragraph.maximumLineHeight = style.lineHeight
        paragraph.firstLineHeadIndent = style.fontSize * 1.3
        if style.textWidth > style.fontSize * 15 {
            paragraph.alignment = .justified
            paragraph.hyphenationFactor = 1
        }
        var attributes: [NSAttributedString.Key: Any] = [
            .font: style.font, .paragraphStyle: paragraph, .foregroundColor: color,
        ]
        attributes[.languageIdentifier] = language
        let result = NSMutableAttributedString(string: text, attributes: attributes)
        if opensChapter, let opening = paragraph.mutableCopy() as? NSMutableParagraphStyle {
            opening.firstLineHeadIndent = 0
            let first = (text as NSString).paragraphRange(for: NSRange(location: 0, length: 0))
            result.addAttribute(.paragraphStyle, value: opening, range: first)
        }
        return result
    }
}
