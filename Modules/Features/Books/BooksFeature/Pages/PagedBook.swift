import DesignSystem
import Domain
import Publishing
import SwiftUI

/// A book to page through. Reading, writing and the print preview are all this view, so a book always looks like one.
struct PagedBook: View {
    /// How the book opens from its cover and closes again.
    struct Opening {
        let isOpen: Bool
        let onClosed: () -> Void
    }

    let book: Book
    let photo: UIImage?
    var purpose = PageSpace.Purpose.reading
    var marks: Set<Passage.ID> = []
    var voice: (() -> BookPageView.Voice)?
    var opening: Opening?
    /// The passage in view. Setting another one turns to its page.
    @Binding var place: Passage.ID?

    @State private var layout = PageLayout()
    /// 0 with the cover closed, 1 with the book open.
    @State private var openness = 0.0
    @State private var hasOpened = false
    /// Counts the pages turned by hand, which are the only ones to feel.
    @State private var turns = 0
    @ScaledMetric(relativeTo: .body) private var bodySize = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let space = space(proxy)
            ZStack {
                Color(purpose == .printing ? .secondarySystemBackground : .systemBackground)
                // It stays under the pages once they are open. A cover that came back only to close would be new on
                // screen, with nothing to move from.
                if opening != nil { cover(space: space).allowsHitTesting(false) }
                if opening == nil || hasOpened, !layout.pages.isEmpty, let style = layout.style {
                    PageCurl(
                        pageCount: layout.pages.count, current: layout.current, isSpread: layout.isSpread,
                        curls: !reduceMotion, onTurn: turn
                    ) { page($0, style: style, space: space) }
                        .id(layout.version)
                }
            }
            .ignoresSafeArea()
            .task(id: Request(book: book, space: space)) {
                await layout.update(book, style: space.style, isSpread: space.isSpread, place: place)
                open()
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: turns)
        .onChange(of: layout.current) { place = layout.visible.first ?? place }
        .onChange(of: place) { layout.open(place) }
        .onChange(of: opening?.isOpen) { _, isOpen in
            if isOpen == false { close() }
        }
    }

    private struct Request: Equatable {
        let book: Book
        let space: PageSpace
    }

    private func space(_ proxy: GeometryProxy) -> PageSpace {
        let safe = proxy.safeAreaInsets
        let size = CGSize(
            width: proxy.size.width + safe.leading + safe.trailing,
            height: proxy.size.height + safe.top + safe.bottom
        )
        return PageSpace(size: size, safeArea: safe, bodySize: bodySize, purpose: purpose)
    }

    @ViewBuilder private func page(_ index: Int, style: PageStyle, space: PageSpace) -> some View {
        if layout.pages.indices.contains(index) {
            let isLeft = layout.isSpread && index.isMultiple(of: 2)
            let view = PageSheet(
                page: layout.pages[index], book: book, photo: photo, style: style, marks: marks, voice: voice,
                spine: isLeft ? .trailing : .leading
            )
            if purpose == .printing {
                view.compositingGroup().shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                    .scaleEffect(space.printScale)
                    .frame(width: style.size.width * space.printScale, height: style.size.height * space.printScale)
                    .frame(
                        width: space.cell.width, height: space.cell.height,
                        alignment: layout.isSpread ? (isLeft ? .trailing : .leading) : .center
                    )
                    .background(Color(.secondarySystemBackground))
            } else {
                view
            }
        }
    }

    private func cover(space: PageSpace) -> some View {
        let style = space.style
        return OpeningBook(openness: openness, space: space.size, page: style.size, isSpread: space.isSpread) {
            CoverView(book: book, photo: photo).clipShape(.rect(cornerRadius: 4))
        } left: {
            Color.page.overlay { if space.isSpread { page(layout.current, style: style, space: space) } }
        } right: {
            Color.page.overlay { page(layout.current + (space.isSpread ? 1 : 0), style: style, space: space) }
        }
    }

    private func turn(to page: Int) {
        layout.current = page
        turns += 1
    }

    private func open() {
        guard opening?.isOpen == true, openness == 0 else { return }
        // The delay lets the closed book arrive from the shelf first.
        withAnimation(reduceMotion ? nil : Motion.openBook.delay(0.45)) {
            openness = 1
        } completion: {
            // Closing the book halfway also ends this animation.
            if openness == 1 { hasOpened = true }
        }
    }

    private func close() {
        hasOpened = false
        withAnimation(reduceMotion ? nil : Motion.closeBook) {
            openness = 0
        } completion: {
            opening?.onClosed()
        }
    }
}
