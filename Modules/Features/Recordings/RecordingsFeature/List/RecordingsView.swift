import DesignSystem
import Domain
import SwiftUI

/// The recordings, newest first. Selecting several starts a book from them.
struct RecordingsView: View {
    @State private var viewModel: RecordingsViewModel
    @State private var editMode = EditMode.inactive

    init(viewModel: RecordingsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List(selection: $viewModel.selection) {
            ForEach(viewModel.rows) { row in
                RecordingRow(row: row, onRetry: { Task { await viewModel.retry(row.id) } })
                    .contentShape(.rect)
                    .onTapGesture { viewModel.open(row.id) }
                    .allowsHitTesting(!editMode.isEditing || row.failure != nil)
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { viewModel.askToDelete([row.id]) }
                    }
            }
        }
        .listStyle(.plain)
        .searchable(text: $viewModel.query, prompt: "Search what you said")
        .overlay { emptyState }
        .navigationTitle("Recordings")
        .toolbar { toolbar }
        .toolbarVisibility(editMode.isEditing ? .hidden : .automatic, for: .tabBar)
        .environment(\.editMode, $editMode)
        .task { await viewModel.load() }
        .confirmationDialog("Delete?", isPresented: $viewModel.isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await viewModel.delete() } }
        } message: {
            Text(viewModel.deleteWarning)
        }
        .alert("Something went wrong", isPresented: $viewModel.isShowingError) {} message: { Text(viewModel.error) }
    }

    @ViewBuilder private var emptyState: some View {
        if viewModel.isEmpty {
            ContentUnavailableView {
                Label("Tell your first story", systemImage: "waveform")
            } description: {
                Text("Start anywhere: a house you lived in, someone you miss, the day everything changed.")
            } actions: {
                Button("Record a story", action: viewModel.record).buttonStyle(.glassProminent)
            }
        } else if viewModel.rows.isEmpty, viewModel.isLoaded {
            ContentUnavailableView.search
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if !viewModel.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                Button(
                    editMode.isEditing ? "Done" : "Select", systemImage: editMode.isEditing ? "checkmark" : "checklist"
                ) {
                    withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    viewModel.selection = []
                }
            }
        }
        if editMode.isEditing {
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Delete", systemImage: "trash", role: .destructive) { viewModel.askToDelete(viewModel.selection) }
                    .disabled(viewModel.selection.isEmpty)
                Spacer()
                Menu("Use in a book", systemImage: "book") {
                    Button("New book", systemImage: "plus") {
                        viewModel.makeBook()
                        editMode = .inactive
                    }
                    ForEach(viewModel.books) { book in
                        Button(book.title) {
                            viewModel.add(to: book.id)
                            editMode = .inactive
                        }
                    }
                }
                .labelStyle(.titleAndIcon)
                .disabled(!viewModel.canUseSelection)
            }
        }
    }
}
