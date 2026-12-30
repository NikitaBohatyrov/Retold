import SwiftUI

/// A book between closed on the table and open at a page. The cover swings on its spine while the book grows to fill
/// the screen. In a spread the inside of the cover becomes the left page.
public struct OpeningBook<Cover: View, Left: View, Right: View>: View, Animatable {
    private var openness: Double
    private let space: CGSize
    private let page: CGSize
    private let isSpread: Bool
    private let cover: Cover
    private let left: Left
    private let right: Right

    /// `openness` goes from 0, closed, to 1, open. `page` is the size of one page in `space`.
    public init(
        openness: Double, space: CGSize, page: CGSize, isSpread: Bool, @ViewBuilder cover: () -> Cover,
        @ViewBuilder left: () -> Left, @ViewBuilder right: () -> Right
    ) {
        self.openness = openness
        self.space = space
        self.page = page
        self.isSpread = isSpread
        self.cover = cover()
        self.left = left()
        self.right = right()
    }

    public var animatableData: Double {
        get { openness }
        set { openness = newValue }
    }

    public var body: some View {
        let closed = closedFrame
        let frame = frame(from: closed)
        ZStack(alignment: .topLeading) {
            fitted(right, from: page, to: frame.size)
                .shadow(color: .black.opacity(0.28 * (1 - openness)), radius: 14, y: 8)
                .offset(x: frame.minX, y: frame.minY)
            Group {
                if openness < 0.5 {
                    fitted(cover, from: closed.size, to: frame.size)
                } else {
                    // The board is seen from behind now, so what is on it has to be turned back.
                    fitted(left, from: page, to: frame.size).scaleEffect(x: -1)
                }
            }
            .rotation3DEffect(.degrees(-180 * openness), axis: (0, 1, 0), anchor: .leading, perspective: 0.35)
            .offset(x: frame.minX, y: frame.minY)
        }
        .frame(width: space.width, height: space.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private var closedFrame: CGRect {
        let width = ClosedBook.width(in: page)
        let height = width / CoverView.aspectRatio
        return CGRect(
            x: (space.width - width) / 2, y: (space.height - height) / 2, width: width, height: height
        )
    }

    private func frame(from closed: CGRect) -> CGRect {
        let open = CGRect(x: isSpread ? space.width / 2 : 0, y: 0, width: page.width, height: page.height)
        func between(_ start: CGFloat, _ end: CGFloat) -> CGFloat { start + (end - start) * openness }
        return CGRect(
            x: between(closed.minX, open.minX), y: between(closed.minY, open.minY),
            width: between(closed.width, open.width), height: between(closed.height, open.height)
        )
    }

    private func fitted(_ view: some View, from size: CGSize, to target: CGSize) -> some View {
        view.frame(width: size.width, height: size.height)
            .scaleEffect(x: target.width / size.width, y: target.height / size.height, anchor: .topLeading)
            .frame(width: target.width, height: target.height, alignment: .topLeading)
    }
}
