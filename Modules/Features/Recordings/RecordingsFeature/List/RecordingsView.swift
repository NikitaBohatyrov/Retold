import DesignSystem
import Domain
import SwiftUI

/// The recordings, newest first. Selecting several starts a book from them.
struct RecordingsView: View {
    @State private var viewModel: RecordingsViewModel
    @Environment(\.scenePhase) private var scenePhase

    init(viewModel: RecordingsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List(selection: $viewModel.selection) {
            if let model = viewModel.speechModel {
                SpeechModelRow(state: model) { Task { await viewModel.downloadSpeechModel() } }
                    .selectionDisabled()
                    .listRowBackground(Color.clear)
            }
            // A row, so it scrolls with the one above when the text is large.
            emptyState
                .selectionDisabled()
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            ForEach(viewModel.rows) { row in
                RecordingRow(row: row, onRetry: { viewModel.retry(row.id) })
                    .contentShape(.rect)
                    .onTapGesture { viewModel.open(row.id) }
                    .allowsHitTesting(!viewModel.isSelecting || row.failure != nil)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    .listRowBackground(Color.clear)
                    .swipeActions {
                        Button("Delete", systemImage: "trash", role: .destructive) { viewModel.askToDelete([row.id]) }
                    }
            }
        }
        .listStyle(.plain)
        .searchable(text: $viewModel.query, prompt: "Search what you said")
        .navigationTitle("Recordings")
        .toolbar { toolbar }
        .toolbarVisibility(viewModel.isSelecting ? .hidden : .automatic, for: .tabBar)
        .environment(\.editMode, .constant(viewModel.isSelecting ? .active : .inactive))
        .task { await viewModel.load() }
        .task(id: viewModel.isFetchingModel) { await viewModel.resumeSpeech() }
        .onChange(of: scenePhase) {
            // The reader may have gone online in the meantime, or made some room.
            if scenePhase == .active { Task { await viewModel.resumeSpeech() } }
        }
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
                Button("Record a story", action: viewModel.record).mainButton()
            }
        } else if viewModel.rows.isEmpty, viewModel.isLoaded {
            ContentUnavailableView.search
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if !viewModel.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                Button(
                    viewModel.isSelecting ? "Done" : "Select",
                    systemImage: viewModel.isSelecting ? "checkmark" : "checklist"
                ) {
                    withAnimation(Motion.layout) { viewModel.isSelecting.toggle() }
                }
            }
        }
        if viewModel.isSelecting {
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    viewModel.askToDelete(viewModel.selection)
                }
                .disabled(viewModel.selection.isEmpty)
                Spacer()
                Menu("Use in a book") {
                    Button("New book", systemImage: "plus", action: viewModel.makeBook)
                    ForEach(viewModel.books) { book in
                        Button(book.title) { viewModel.add(to: book.id) }
                    }
                }
                .disabled(!viewModel.canUseSelection)
            }
        }
    }
}
