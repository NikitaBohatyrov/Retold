import DesignSystem
import Publishing
import SwiftUI

/// A small book that opens and closes when it is tapped. It is a picture of a book, so its words are as large as its
/// pages allow, whatever the reader's text size.
struct OpeningDemo: View {
    @State private var isOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let page = Self.page(in: proxy.size)
            Button {
                withAnimation(reduceMotion ? nil : isOpen ? Motion.closeBook : Motion.openBook) { isOpen.toggle() }
            } label: {
                OpeningBook(
                    openness: isOpen ? 1 : 0, space: CGSize(width: page.width * 2, height: page.height), page: page,
                    isSpread: true
                ) {
                    CoverView(title: String(localized: "My Life"), author: "", style: .oxblood, photo: nil)
                        .clipShape(.rect(cornerRadius: 4))
                } left: {
                    SamplePage(title: nil, text: String(localized: "for everyone who asked"), isCentred: true)
                } right: {
                    SamplePage(title: SampleTelling.chapter, text: SampleTelling.faithful.text)
                }
            }
            .buttonStyle(.plain)
            .minimumScaleFactor(0.5).dynamicTypeSize(.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(isOpen ? "Close the book" : "Open the book")
        }
    }

    private static func page(in space: CGSize) -> CGSize {
        let width = min(space.width / 2, space.height * CoverView.aspectRatio)
        return CGSize(width: width, height: width / CoverView.aspectRatio)
    }
}
