import DesignSystem
import Domain
import SwiftUI

/// The writing as it happens, then every change for the reader to keep or discard.
struct WritingView: View {
    @State private var viewModel: WritingViewModel
    private let connectAI: (_ onDone: @escaping () -> Void) -> AnyView

    init(viewModel: WritingViewModel, connectAI: @escaping (_ onDone: @escaping () -> Void) -> AnyView) {
        _viewModel = State(initialValue: viewModel)
        self.connectAI = connectAI
    }

    var body: some View {
        content
            .navigationTitle("Your book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .interactiveDismissDisabled()
            .task(id: viewModel.attempt) { await viewModel.run() }
            .sheet(isPresented: $viewModel.isConnecting) {
                NavigationStack { connectAI(viewModel.retry) }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .writing(let step):
            VStack(spacing: Spacing.m) {
                ProgressView().controlSize(.large)
                Text(step).font(.system(.title3, design: .serif)).multilineTextAlignment(.center)
                Text("This can take a minute. Nothing changes until you say so.").font(.subheadline)
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(Spacing.l)
        case .review(let changes):
            List(changes) { ChangeRow(change: $0) }.listStyle(.plain)
        case .unchanged:
            ContentUnavailableView(
                "Nothing to change", systemImage: "book.closed",
                description: Text("These stories are already in the book, or there was nothing in them to tell.")
            )
        case .failed(let message, let needsAccount):
            ContentUnavailableView {
                Label(needsAccount ? "Connect your AI" : "Not written yet", systemImage: "sparkles")
            } description: {
                Text(message)
            } actions: {
                if needsAccount {
                    Button("Connect your AI", action: viewModel.connect).buttonStyle(.glassProminent)
                } else {
                    Button("Try again", action: viewModel.retry).buttonStyle(.glassProminent)
                }
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if case .review = viewModel.state {
            ToolbarItem(placement: .cancellationAction) { Button("Discard", action: viewModel.close) }
            ToolbarItem(placement: .confirmationAction) { Button("Keep") { Task { await viewModel.keep() } } }
        } else {
            ToolbarItem(placement: .cancellationAction) { Button("Close", action: viewModel.close) }
        }
    }
}
