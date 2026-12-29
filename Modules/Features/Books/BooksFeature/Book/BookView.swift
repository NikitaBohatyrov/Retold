import DesignSystem
import Domain
import Library
import Publishing
import QuickLook
import SwiftUI

/// One book: its cover, its chapters and what can be done with it.
struct BookView: View {
    @State private var viewModel: BookViewModel
    @State private var isConfirmingDelete = false

    init(viewModel: BookViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        if let book = viewModel.book {
            List {
                Section {
                    VStack(spacing: Spacing.l) {
                        CoverView(book: book, photo: viewModel.photo)
                            .clipShape(.rect(cornerRadius: 4))
                            .shadow(color: .black.opacity(0.28), radius: 14, y: 8)
                            .frame(maxWidth: 220)
                        if book.isEmpty {
                            Text("This book is waiting for its first story.").foregroundStyle(.secondary)
                        } else {
                            Button("Read", systemImage: "book", action: viewModel.read)
                                .buttonStyle(.glassProminent).controlSize(.large)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
                }
                ForEach(book.acts.filter { !$0.passages.isEmpty }) { act in
                    ChapterRow(act: act) { viewModel.retell(act.id, in: $0) }
                }
            }
            .listStyle(.plain)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar(book) }
            .quickLookPreview($viewModel.preview)
            .overlay { if viewModel.isExporting { ProgressView("Setting the pages…").padding().glassEffect() } }
            .confirmationDialog("Delete this book?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { Task { await viewModel.delete() } }
            } message: { Text("Its text and cover will be gone for good. The recordings stay.") }
            .alert("Something went wrong", isPresented: $viewModel.isShowingError) {} message: { Text(viewModel.error) }
        }
    }

    @ToolbarContentBuilder private func toolbar(_ book: Book) -> some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu("Add a story", systemImage: "plus") {
                ForEach(viewModel.unusedRecordings) { recording in
                    Button(recording.displayTitle) { viewModel.add(recording.id) }
                }
            }
            .disabled(viewModel.unusedRecordings.isEmpty)
        }
        ToolbarItem(placement: .primaryAction) {
            Menu("Share", systemImage: "square.and.arrow.up") {
                Button("PDF to print", systemImage: "printer") { Task { await viewModel.exportPDF() } }
                Button("Web copy", systemImage: "safari") { Task { await viewModel.exportWeb() } }
            }
            .disabled(book.isEmpty || viewModel.isExporting)
        }
        ToolbarItem(placement: .secondaryAction) {
            Button("Cover and title", systemImage: "paintbrush", action: viewModel.editDetails)
        }
        ToolbarItem(placement: .secondaryAction) {
            Button("Delete book", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
        }
    }
}
