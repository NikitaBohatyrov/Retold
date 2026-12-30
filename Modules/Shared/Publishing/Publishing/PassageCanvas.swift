import SwiftUI

/// Draws a passage's lines on the page. SwiftUI's own text can't be justified or hyphenated.
struct PassageCanvas: View {
    let block: BookPage.Block
    let style: PageStyle
    let ink: Color
    @Environment(\.self) private var environment

    var body: some View {
        let color = UIColor(cgColor: ink.resolve(in: environment).cgColor)
        Canvas { context, _ in
            context.withCGContext { canvas in
                UIGraphicsPushContext(canvas)
                TypesetPassage(block.passage, style: style, color: color).draw(block.lines)
                UIGraphicsPopContext()
            }
        }
        .frame(width: style.textWidth, height: CGFloat(block.lines.count) * style.lineHeight)
        .accessibilityElement()
        .accessibilityLabel(block.text)
    }
}
