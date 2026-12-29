import DesignSystem
import SwiftUI

/// What the reader asked of every later writing, to look at and to end.
struct RulesView: View {
    let viewModel: TalkViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(viewModel.talk.draft.rules, id: \.self, content: row)
                } footer: {
                    if !viewModel.talk.draft.rules.isEmpty {
                        Text("Your AI follows these whenever it writes or retells this book.")
                    }
                }
            }
            .overlay {
                if viewModel.talk.draft.rules.isEmpty {
                    ContentUnavailableView(
                        "No rules yet", systemImage: "checklist",
                        description: Text("Say in the chat what should always hold, such as a name never to use.")
                    )
                }
            }
            .disabled(viewModel.isSaving)
            .navigationTitle("Rules for this book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }.tint(.clothOxblood)
                }
            }
        }
        .modifier(SaveAlert(viewModel: viewModel, isOnTop: true))
        .presentationDetents([.medium, .large])
    }

    private func row(_ rule: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(rule)
                if !viewModel.talk.book.rules.contains(rule) {
                    Text("Not kept yet").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: Spacing.s)
            Button(role: .destructive) {
                Task { await viewModel.remove(rule) }
            } label: {
                Image(systemName: "trash").frame(minWidth: 44, minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove the rule “\(rule)”")
        }
    }
}
