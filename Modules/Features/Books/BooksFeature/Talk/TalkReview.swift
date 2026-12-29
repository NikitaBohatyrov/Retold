import DesignSystem
import Domain
import SwiftUI

/// The draft the chat made, as pages, to keep or not.
struct TalkReview: View {
    @Bindable var viewModel: TalkViewModel

    var body: some View {
        PagedBook(
            book: viewModel.book, photo: viewModel.photo, marks: viewModel.marks, bookmark: viewModel.bookmark
        )
        .overlay(alignment: .topLeading) {
            Button("Back to the chat", systemImage: "chevron.backward") { viewModel.isReviewing = false }
                .labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
                .padding(.horizontal, Spacing.m)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.s) {
                let notes = viewModel.talk.changes.unseen
                if !notes.isEmpty {
                    DraftNote(title: "Also changed") {
                        ForEach(notes, id: \.self) { Text($0).font(.callout) }
                    }
                }
                ReviewBar(
                    showsBefore: $viewModel.showsBefore, canCompare: viewModel.canCompare,
                    isSaving: viewModel.isSaving, onDiscard: viewModel.discard, onKeep: viewModel.keep
                )
            }
            .padding(.horizontal, Spacing.m).padding(.bottom, Spacing.xs)
        }
        .statusBarHidden()
        .modifier(SaveAlert(viewModel: viewModel, isOnTop: true))
    }
}
