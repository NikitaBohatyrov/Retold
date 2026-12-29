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
    @ScaledMetric(relativeTo: .body) private var bodySize = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let space = space(proxy)
            ZStack {
                Color(purpose == .printing ? .secondarySystemBackground : .systemBackground)
                if !layout.pages.isEmpty, let style = layout.style {
                    if opening == nil || hasOpened {
                        PageCurl(
                            pageCount: layout.pages.count, current: $layout.current, isSpread: layout.isSpread,
                            curls: !reduceMotion
                        ) { page($0, style: style, space: space) }
                            .id(layout.version)
                    } else {
                        cover(style: style, space: space)
                    }
                }
            }
            .ignoresSafeArea()
            .task(id: Request(book: book, space: space)) {
                await layout.update(book, style: space.style, isSpread: space.isSpread, place: place)
                open()
            }
        }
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

    private func cover(style: PageStyle, space: PageSpace) -> some View {
        OpeningBook(openness: openness, space: space.size, page: style.size, isSpread: layout.isSpread) {
            CoverView(book: book, photo: photo).clipShape(.rect(cornerRadius: 4))
        } left: {
            if layout.isSpread { page(layout.current, style: style, space: space) } else { Color.page }
        } right: {
            page(layout.current + (layout.isSpread ? 1 : 0), style: style, space: space)
        }
    }

    private func open() {
        guard opening?.isOpen == true, !hasOpened else { return }
        // The book first arrives from the shelf, closed.
        withAnimation(reduceMotion ? nil : .smooth(duration: 1).delay(0.35)) {
            openness = 1
        } completion: {
            hasOpened = true
        }
    }

    private func close() {
        hasOpened = false
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) {
            openness = 0
        } completion: {
            opening?.onClosed()
        }
    }
}
