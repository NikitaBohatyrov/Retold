import DesignSystem
import Domain
import Library
import Publishing
import SwiftUI

/// The books, face out.
struct ShelfView: View {
    let store: BookStore
    let onOpen: (Book.ID) -> Void
    let onNew: () -> Void
    @State private var error: String?

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Spacing.l)], spacing: Spacing.l) {
                ForEach(store.books) { book in
                    Button { onOpen(book.id) } label: {
                        CoverView(book: book, photo: store.photos[book.id].flatMap(UIImage.init(data:)))
                            .clipShape(.rect(cornerRadius: 3))
                            .shadow(color: .black.opacity(0.25), radius: 8, y: 5)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(Spacing.l)
        }
        .overlay {
            if store.isLoaded, store.books.isEmpty {
                ContentUnavailableView {
                    Label("No books yet", systemImage: "book.closed")
                } description: {
                    Text("Pick some recordings and Retold works them into chapters.")
                } actions: {
                    Button("New book", action: onNew).buttonStyle(.glassProminent)
                }
            }
        }
        .navigationTitle("Books")
        .toolbar { Button("New book", systemImage: "plus", action: onNew) }
        .task {
            do { try await store.load() } catch { self.error = error.explanation }
        }
        .alert("Can't open your books", isPresented: .constant(error != nil)) {
            Button("Close") { error = nil }
        } message: { Text(error ?? "") }
    }
}
