import DesignSystem
import Domain
import SwiftUI

/// A cloth-bound cover: thread stitched down the spine, the photo set into the cloth, the title pressed under it.
///
/// It is artwork, so its text scales with the cover and not with the reader's text size.
public struct CoverView: View {
    /// A5, the size the book prints at.
    public nonisolated static let aspectRatio = 148.0 / 210.0

    private let title: String
    private let author: String
    private let style: CoverStyle
    private let photo: UIImage?

    public init(book: Book, photo: UIImage?) {
        self.init(title: book.title, author: book.author, style: book.cover, photo: photo)
    }

    public init(title: String, author: String, style: CoverStyle, photo: UIImage?) {
        self.title = title
        self.author = author
        self.style = style
        self.photo = photo
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                style.cloth
                Canvas { context, size in Self.drawBinding(in: context, size: size, thread: threadColor) }
                VStack(spacing: width * 0.07) {
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFill()
                            .frame(width: width * 0.62, height: width * 0.68).clipped()
                            .border(.black.opacity(0.35), width: max(0.5, width * 0.004))
                    }
                    Text(title)
                        .font(.system(size: width * (photo == nil ? 0.15 : 0.1), weight: .medium, design: .serif))
                        .multilineTextAlignment(.center).lineLimit(photo == nil ? 5 : 2).minimumScaleFactor(0.5)
                    if !author.isEmpty {
                        Text(author).font(.system(size: width * 0.055, design: .serif)).lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
                .foregroundStyle(Color(red: 0.98, green: 0.94, blue: 0.86))
                .padding(.leading, width * 0.19).padding(.trailing, width * 0.09).padding(.vertical, width * 0.1)
            }
        }
        .aspectRatio(Self.aspectRatio, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(author.isEmpty ? title : String(localized: "\(title), by \(author)"))
    }

    /// Marigold thread would vanish on marigold cloth.
    private var threadColor: Color {
        style == .marigold ? .clothWalnut : .clothMarigold
    }

    private static func drawBinding(in context: GraphicsContext, size: CGSize, thread: Color) {
        let width = size.width
        context.fill(
            Path(CGRect(x: width * 0.085, y: 0, width: width * 0.012, height: size.height)),
            with: .color(.black.opacity(0.22))
        )
        var seam = Path()
        seam.move(to: CGPoint(x: width * 0.05, y: width * 0.05))
        seam.addLine(to: CGPoint(x: width * 0.05, y: size.height - width * 0.05))
        context.stroke(seam, with: .color(thread), style: StrokeStyle(
            lineWidth: max(1, width * 0.012), lineCap: .round, dash: [width * 0.045, width * 0.04]
        ))
    }
}
