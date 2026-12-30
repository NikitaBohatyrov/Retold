import DesignSystem
import Domain
import Library
import SwiftUI

/// The books, standing on shelves with their covers out.
struct ShelfView: View {
    let store: BookStore
    let covers: Namespace.ID
    let onOpen: (Book.ID) -> Void
    let onEditDetails: (Book.ID) -> Void
    let onNew: () -> Void
    let onOpenAI: () -> Void
    let onOpenSample: () async throws -> Void
    @State private var width = 0.0
    @State private var bookToDelete: Book?
    @State private var error: String?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Spacing.xl) {
                ForEach(rows, id: \.first?.id) { shelf($0) }
            }
            .padding(.top, Spacing.l)
        }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width = $0 }
        .overlay {
            if store.isLoaded, store.books.isEmpty {
                ContentUnavailableView {
                    Label("No books yet", systemImage: "book.closed")
                } description: {
                    Text("""
                    Pick some recordings and Retold works them into chapters. Or look at a finished book first. Its \
                    stories are invented, and told by an AI voice.
                    """)
                } actions: {
                    Button("New book", action: onNew).mainButton()
                    Button("Open the sample book") { Task { await attempt(onOpenSample) } }
                }
            }
        }
        .navigationTitle("Books")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("AI Connect", systemImage: "sparkles", action: onOpenAI)
            }
            ToolbarItem(placement: .primaryAction) { Button("New book", systemImage: "plus", action: onNew) }
        }
        .task { await attempt { try await store.load() } }
        .confirmationDialog(
            "Delete this book?",
            isPresented: .init(get: { bookToDelete != nil }, set: { if !$0 { bookToDelete = nil } }),
            titleVisibility: .visible, presenting: bookToDelete
        ) { book in
            Button("Delete", role: .destructive) { Task { await attempt { try await store.delete(book.id) } } }
        } message: { _ in Text("Its text and cover will be gone for good. The recordings stay.") }
        .alert("Something went wrong", isPresented: .init(get: { error != nil }, set: { if !$0 { error = nil } })) {
        } message: { Text(error ?? "") }
    }

    private var columns: Int { max(2, Int(width / 210)) }

    private var rows: [[Book]] {
        stride(from: 0, to: store.books.count, by: columns).map { start in
            Array(store.books[start..<min(store.books.count, start + columns)])
        }
    }

    private func shelf(_ books: [Book]) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: Spacing.l) {
                ForEach(books) { book in
                    Button { onOpen(book.id) } label: {
                        BoundBook(book: book, photo: store.photos[book.id].flatMap(UIImage.init(data:)))
                            .matchedTransitionSource(id: book.id, in: covers)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Cover and title", systemImage: "paintbrush") { onEditDetails(book.id) }
                        Button("Delete", systemImage: "trash", role: .destructive) { bookToDelete = book }
                    }
                }
                ForEach(books.count..<max(columns, books.count), id: \.self) { _ in Color.clear.frame(height: 1) }
            }
            .padding(.horizontal, Spacing.l)
            Rectangle().fill(Color.clothWalnut).frame(height: 10)
                .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.18)).frame(height: 1) }
                .shadow(color: .black.opacity(0.3), radius: 6, y: 5)
        }
    }

    private func attempt(_ work: () async throws -> Void) async {
        do { try await work() } catch { self.error = error.explanation }
    }
}
