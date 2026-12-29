import DesignSystem
import Domain
import Publishing
import SwiftUI

/// A closed book seen a little from the side: its cover, and the edges of its pages, thicker the more it holds.
struct BoundBook: View {
    let book: Book
    let photo: UIImage?

    var body: some View {
        CoverView(book: book, photo: photo)
            .clipShape(.rect(
                topLeadingRadius: 2, bottomLeadingRadius: 2, bottomTrailingRadius: 3, topTrailingRadius: 3
            ))
            .padding(.trailing, thickness)
            .background(alignment: .trailing) {
                ZStack(alignment: .leading) {
                    UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3).fill(book.cover.cloth)
                        .overlay(Color.black.opacity(0.25))
                    pages.padding(.vertical, 4).padding(.trailing, 2)
                }
                .frame(width: thickness + 4)
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.3), radius: 5, x: 4, y: 2)
    }

    private var thickness: CGFloat {
        let words = book.passages.reduce(0) { $0 + $1.text.utf8.count } / 6
        return 7 + min(11, CGFloat(words) / 1_500)
    }

    private var pages: some View {
        Canvas { context, size in
            let paper = Color(red: 0.95, green: 0.92, blue: 0.85)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
            for x in stride(from: 4.5, to: size.width, by: 1.5) {
                let edge = CGRect(x: x, y: 0, width: 0.5, height: size.height)
                context.fill(Path(edge), with: .color(.black.opacity(0.22)))
            }
        }
    }
}
