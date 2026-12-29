import DesignSystem
import Domain
import Library
import Publishing
import SwiftUI

/// The book, open. Everything that can be done with it is in one menu, so the page stays a page.
struct ReaderView: View {
    @State private var viewModel: ReaderViewModel

    init(viewModel: ReaderViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        if let book = viewModel.book {
            PagedBook(
                book: book, photo: viewModel.photo, voice: viewModel.voice,
                opening: .init(isOpen: viewModel.isOpen, onClosed: viewModel.closed), place: $viewModel.place
            )
            .overlay(alignment: .top) { controls(book) }
            .statusBarHidden()
            .persistentSystemOverlays(.hidden)
            // A swipe turns the page here, so it must not close the book.
            .interactiveDismissDisabled()
        }
    }

    private func controls(_ book: Book) -> some View {
        HStack {
            Button("Close", systemImage: "xmark", action: viewModel.close)
            Spacer()
            Menu("Book", systemImage: "ellipsis") { menu(book) }
        }
        .labelStyle(.iconOnly).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
        .padding(.horizontal, Spacing.m)
        .opacity(viewModel.isOpen ? 1 : 0)
    }

    @ViewBuilder private func menu(_ book: Book) -> some View {
        if viewModel.chapters.count > 1 {
            Menu("Contents", systemImage: "list.bullet") {
                ForEach(viewModel.chapters) { chapter in
                    Button(chapter.title) { viewModel.turn(to: chapter) }
                }
            }
        }
        if !viewModel.unusedRecordings.isEmpty {
            Menu("Add a story", systemImage: "waveform.badge.plus") {
                ForEach(viewModel.unusedRecordings) { recording in
                    Button(recording.displayTitle) { viewModel.add(recording.id) }
                }
            }
        }
        if let chapter = viewModel.chapter {
            Menu {
                ForEach(Tone.allCases) { tone in Button(tone.name) { viewModel.retell(in: tone) } }
            } label: {
                Label("Retell “\(chapter.title)”", systemImage: "quote.bubble")
            }
        }
        Button("Cover and title", systemImage: "paintbrush", action: viewModel.editDetails)
        if !book.isEmpty {
            Divider()
            Button("Print", systemImage: "printer", action: viewModel.print)
            ShareLink(
                item: WebBook(book: book, photo: viewModel.photoData), preview: SharePreview(book.title)
            ) { Label("Share as a web page", systemImage: "safari") }
        }
    }
}
