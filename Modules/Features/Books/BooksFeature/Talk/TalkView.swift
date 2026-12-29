import DesignSystem
import Domain
import SwiftUI

/// "Talk to your book": the chat, the rules it left, and a way to look at what it changed.
struct TalkView: View {
    @State private var viewModel: TalkViewModel
    private let chat: (ChatSetup, @escaping ChatToolHandler) -> AnyView

    init(viewModel: TalkViewModel, chat: @escaping (ChatSetup, @escaping ChatToolHandler) -> AnyView) {
        _viewModel = State(initialValue: viewModel)
        self.chat = chat
    }

    var body: some View {
        NavigationStack {
            chat(viewModel.setup, viewModel.talk.perform)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if viewModel.talk.hasChanges { changesBar }
                }
                .animation(.default, value: viewModel.talk.hasChanges)
                .background(Color.page)
                .navigationTitle("Talk to your book")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .interactiveDismissDisabled(viewModel.talk.hasChanges)
        .sheet(isPresented: $viewModel.isShowingRules) { RulesView(viewModel: viewModel) }
        .fullScreenCover(isPresented: $viewModel.isReviewing) { TalkReview(viewModel: viewModel) }
        .modifier(SaveAlert(viewModel: viewModel, isOnTop: !viewModel.isReviewing && !viewModel.isShowingRules))
    }

    private var changesBar: some View {
        HStack {
            Text("^[\(viewModel.talk.changes.count) change](inflect: true)")
                .font(.system(.callout, design: .serif))
            Spacer(minLength: Spacing.s)
            Button("Review", action: viewModel.review).mainButton().fixedSize()
                .accessibilityLabel("Review changes")
        }
        .padding(.horizontal, Spacing.m).padding(.vertical, Spacing.xs)
        .background(Color.page)
        .overlay(alignment: .bottom) { Divider() }
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", action: viewModel.close)
                .confirmationDialog(
                    "Keep the changes from this chat?", isPresented: $viewModel.isAskingToClose,
                    titleVisibility: .visible
                ) {
                    Button("Keep changes") { Task { await viewModel.keepAndClose() } }
                    Button("Discard changes", role: .destructive, action: viewModel.discardAndClose)
                } message: {
                    Text("Your book doesn't have them yet.")
                }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Rules", systemImage: "checklist") { viewModel.isShowingRules = true }
        }
    }
}
