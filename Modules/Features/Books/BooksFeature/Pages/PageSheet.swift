import Domain
import Publishing
import SwiftUI

/// A page bound at one side, where the paper falls into shadow. It reads the voice itself, so only the pages in view
/// redraw when a passage starts to play.
struct PageSheet: View {
    let page: BookPage
    let book: Book
    let photo: UIImage?
    let style: PageStyle
    let marks: Set<Passage.ID>
    let voice: (() -> BookPageView.Voice)?
    let spine: HorizontalEdge

    var body: some View {
        BookPageView(page: page, book: book, photo: photo, style: style, marks: marks, voice: voice?())
            .overlay(alignment: spine == .leading ? .leading : .trailing) {
                if page.content != .cover, page.content != .outside {
                    LinearGradient(
                        colors: [.black.opacity(0.16), .black.opacity(0.04), .clear],
                        startPoint: spine == .leading ? .leading : .trailing,
                        endPoint: spine == .leading ? .trailing : .leading
                    )
                    .frame(width: style.size.width * 0.07)
                    .allowsHitTesting(false)
                }
            }
    }
}
