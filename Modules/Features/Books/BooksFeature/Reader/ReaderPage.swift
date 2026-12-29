import Publishing
import SwiftUI

/// A page of the reader. It reads the player itself, so only the pages in view redraw when a voice starts.
struct ReaderPage: View {
    let viewModel: ReaderViewModel
    let page: BookPage
    let style: PageStyle

    var body: some View {
        BookPageView(
            page: page, book: viewModel.book, photo: viewModel.photo, style: style,
            voice: .init(playing: viewModel.playing, canPlay: viewModel.canPlay) { id in
                Task { await viewModel.toggle(id) }
            }
        )
    }
}
