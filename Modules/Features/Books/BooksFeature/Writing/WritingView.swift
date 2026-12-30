import DesignSystem
import Domain
import SwiftUI

/// The book while it is written: the pages fill in as the AI works, and stay a draft until the reader keeps them.
struct WritingView: View {
    @State private var viewModel: WritingViewModel
    private let connectAI: (_ onDone: @escaping () -> Void) -> AnyView

    init(viewModel: WritingViewModel, connectAI: @escaping (_ onDone: @escaping () -> Void) -> AnyView) {
        _viewModel = State(initialValue: viewModel)
        self.connectAI = connectAI
    }

    var body: some View {
        content
            .statusBarHidden()
            .task(id: viewModel.attempt) { await viewModel.run() }
            .alert("Can't save this", isPresented: $viewModel.isShowingSaveError) {
            } message: { Text("\(viewModel.saveError) The new pages are still here, so you can keep them again.") }
            .sheet(isPresented: $viewModel.isConnecting) {
                NavigationStack { connectAI(viewModel.retry) }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .writing, .review: pages
        case .unchanged:
            ContentUnavailableView {
                Label("Nothing to change", systemImage: "book.closed")
            } description: {
                Text("These stories are already in the book, or there was nothing in them to tell.")
            } actions: {
                Button("Close", action: viewModel.close).buttonStyle(.glass)
            }
        case .failed(let message, let needsAccount):
            ContentUnavailableView {
                Label(needsAccount ? "Set up AI Connect" : "Not written yet", systemImage: "sparkles")
            } description: {
                Text(message)
            } actions: {
                if needsAccount {
                    Button("Open AI Connect", action: viewModel.connect).mainButton()
                } else {
                    Button("Try again", action: viewModel.retry).mainButton()
                }
                Button("Close", action: viewModel.close).buttonStyle(.glass)
            }
        }
    }

    @ViewBuilder private var pages: some View {
        if let book = viewModel.book {
            PagedBook(book: book, photo: viewModel.photo, marks: viewModel.marks, bookmark: viewModel.bookmark)
                .safeAreaInset(edge: .bottom) { bar.padding(.horizontal, Spacing.m).padding(.bottom, Spacing.xs) }
        }
    }

    @ViewBuilder private var bar: some View {
        if case .writing(let step) = viewModel.state {
            HStack(spacing: Spacing.s) {
                ProgressView()
                VStack(alignment: .leading) {
                    Text(step).font(.system(.callout, design: .serif)).lineLimit(2)
                    Text("AI Connect by TensorPass").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button("Stop", action: viewModel.stop)
            }
            .padding(.horizontal, Spacing.m).padding(.vertical, Spacing.s)
            .glassEffect()
            .frame(maxWidth: 520)
        } else {
            VStack(spacing: Spacing.s) {
                if let note = viewModel.unfinishedNote {
                    UnfinishedNote(text: note, onConnect: viewModel.needsAccount ? { viewModel.connect() } : nil)
                }
                ReviewBar(
                    showsBefore: $viewModel.showsBefore, canCompare: viewModel.canCompare, isSaving: viewModel.isSaving,
                    onContinue: viewModel.unfinished == nil ? nil : { viewModel.retry() },
                    onDiscard: viewModel.close, onKeep: viewModel.keep
                )
            }
        }
    }
}
