import DesignSystem
import SwiftUI

/// What a recording is about, its key moments to hear, and everything that was said.
struct RecordingDetailView: View {
    @State private var viewModel: RecordingDetailViewModel

    init(viewModel: RecordingDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text(viewModel.title).font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
                    Text(viewModel.facts).font(.subheadline).foregroundStyle(.secondary)
                    if viewModel.isSample {
                        Text("From the sample book: an invented story, told by an AI voice.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    if !viewModel.summary.isEmpty { Text(viewModel.summary).padding(.top, Spacing.xxs) }
                    Button(
                        viewModel.isPlayingAll ? "Stop" : "Listen",
                        systemImage: viewModel.isPlayingAll ? "stop.fill" : "play.fill"
                    ) {
                        Task { await viewModel.toggleAll() }
                    }
                    .buttonStyle(.glass)
                    .tint(.thread)
                    .padding(.top, Spacing.xxs)
                }
                .listRowSeparator(.hidden)
            }
            if !viewModel.people.isEmpty || !viewModel.places.isEmpty {
                Section {
                    if !viewModel.people.isEmpty { LabeledContent("People", value: viewModel.people) }
                    if !viewModel.places.isEmpty { LabeledContent("Places", value: viewModel.places) }
                }
            }
            lines("Moments", viewModel.moments)
            lines("Everything you said", viewModel.paragraphs)
            if !viewModel.books.isEmpty {
                Section("Used in") { ForEach(viewModel.books, id: \.self) { Label($0, systemImage: "book.closed") } }
            }
        }
        .listStyle(.plain)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Make a book", systemImage: "book") { viewModel.makeBook() }.disabled(viewModel.paragraphs.isEmpty)
        }
        .onDisappear { viewModel.stop() }
        .alert("Can't play this", isPresented: $viewModel.isShowingError) {} message: { Text(viewModel.error) }
    }

    @ViewBuilder
    private func lines(_ title: LocalizedStringKey, _ lines: [RecordingDetailViewModel.Line]) -> some View {
        if !lines.isEmpty {
            Section(title) {
                ForEach(lines) { line in
                    Button { Task { await viewModel.toggle(line) } } label: {
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                            Text(line.time).font(.footnote).monospacedDigit().foregroundStyle(Color.thread)
                            Text(line.text).foregroundStyle(.primary).frame(maxWidth: .infinity, alignment: .leading)
                            if viewModel.playing == line.id {
                                Image(systemName: "waveform").foregroundStyle(Color.thread)
                                    .symbolEffect(.variableColor.iterative).accessibilityLabel("Playing")
                            }
                        }
                    }
                    .accessibilityHint("Plays this moment")
                }
            }
        }
    }
}
