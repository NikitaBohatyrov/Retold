import DesignSystem
import Domain
import Library
import Publishing
import SwiftUI

/// The book as it prints, to page through before it goes to paper.
struct PrintPreview: View {
    private let book: Book
    private let photo: Data?
    @State private var bookmark: Bookmark
    private let onClose: () -> Void
    @State private var isPreparing = false
    @State private var error: String?

    /// Starts at the page the reader has open, and leaves the reader there.
    init(book: Book, photo: Data?, place: BookPlace?, onClose: @escaping () -> Void) {
        self.book = book
        self.photo = photo
        self.onClose = onClose
        _bookmark = State(initialValue: Bookmark(place))
    }

    var body: some View {
        NavigationStack {
            PagedBook(book: book, photo: image, purpose: .printing, bookmark: bookmark)
                .navigationTitle("A5 pages")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark", action: onClose)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: PrintableBook(book: book, photo: photo), preview: SharePreview(book.title))
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Print", systemImage: "printer") { Task { await print() } }.disabled(isPreparing)
                    }
                }
        }
        .alert("Can't print this", isPresented: .init(get: { error != nil }, set: { if !$0 { error = nil } })) {
        } message: { Text(error ?? "") }
    }

    private var image: UIImage? { photo.flatMap(UIImage.init(data:)) }

    private func print() async {
        isPreparing = true
        defer { isPreparing = false }
        do {
            let printer = UIPrintInteractionController.shared
            printer.printingItem = try await PrintExporter().export(book, photo: image)
            printer.present(animated: true)
        } catch {
            self.error = error.explanation
        }
    }
}
