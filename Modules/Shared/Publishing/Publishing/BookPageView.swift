import DesignSystem
import Domain
import SwiftUI

/// A page as the reader and the printer show it.
///
/// On screen a passage told in a recording has a stitch in the margin. Tapping the passage plays it.
public struct BookPageView: View {
    /// Which passages can be heard and which one is playing.
    public struct Voice {
        let playing: Passage.ID?
        let canPlay: (Passage.ID) -> Bool
        let onTap: (Passage.ID) -> Void

        public init(
            playing: Passage.ID?, canPlay: @escaping (Passage.ID) -> Bool, onTap: @escaping (Passage.ID) -> Void
        ) {
            self.playing = playing
            self.canPlay = canPlay
            self.onTap = onTap
        }
    }

    private let page: BookPage
    private let book: Book
    private let photo: UIImage?
    private let style: PageStyle
    private let voice: Voice?

    public init(page: BookPage, book: Book, photo: UIImage?, style: PageStyle, voice: Voice? = nil) {
        self.page = page
        self.book = book
        self.photo = photo
        self.style = style
        self.voice = voice
    }

    public var body: some View {
        content
            .frame(width: style.size.width, height: style.size.height)
            .background(paper)
            .foregroundStyle(style.isPrint ? .black : Color.ink)
    }

    private var paper: Color { style.isPrint ? .white : .page }

    @ViewBuilder private var content: some View {
        switch page.content {
        case .blank: paper
        case .cover: cover
        case .title: titlePage
        case .text(let chapter, let blocks): text(chapter, blocks)
        }
    }

    @ViewBuilder private var cover: some View {
        let view = CoverView(book: book, photo: photo)
        if style.isPrint {
            view
        } else {
            view.clipShape(.rect(cornerRadius: 4)).shadow(color: .black.opacity(0.3), radius: 14, y: 8).padding(36)
        }
    }

    private var titlePage: some View {
        VStack(spacing: style.fontSize) {
            Text(book.title).font(Font(style.headingFont)).accessibilityAddTraits(.isHeader)
            if !book.author.isEmpty { Text(book.author).font(Font(style.font)) }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, style.margins.left)
    }

    private func text(_ chapter: String?, _ blocks: [BookPage.Block]) -> some View {
        VStack(alignment: .leading, spacing: style.lineSpacing) {
            if let chapter {
                Text(chapter).font(Font(style.headingFont)).accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, style.headingTop)
                    .padding(.bottom, style.headingBottom - style.lineSpacing)
            }
            ForEach(blocks) { passage($0) }
        }
        .frame(width: style.textWidth, height: style.textHeight, alignment: .topLeading)
        .padding(EdgeInsets(
            top: style.margins.top, leading: style.margins.left, bottom: style.margins.bottom,
            trailing: style.margins.right
        ))
        .overlay(alignment: .bottom) {
            if let number = page.number {
                Text(number, format: .number).font(Font(style.font.withSize(style.fontSize * 0.8)))
                    .padding(.bottom, style.margins.bottom * 0.45)
                    .accessibilityLabel("Page \(number)")
            }
        }
    }

    @ViewBuilder private func passage(_ block: BookPage.Block) -> some View {
        let text = Text(block.text).font(Font(style.font)).lineSpacing(style.lineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        if let voice, voice.canPlay(block.passageID) {
            let isPlaying = voice.playing == block.passageID
            Button { voice.onTap(block.passageID) } label: {
                text.contentShape(.rect).overlay(alignment: .topLeading) {
                    Stitch(isActive: isPlaying).offset(x: -16)
                }
            }
            .buttonStyle(.plain)
            .accessibilityValue(isPlaying ? "Playing" : "")
            .accessibilityHint(isPlaying ? "Stops the voice" : "Plays it as you told it")
        } else {
            text
        }
    }
}
