import Domain
import Library
import Navigation
import SwiftUI

/// The books flow: the shelf, a book, writing into it and reading it.
@Observable
public final class BooksCoordinator {
    public struct Dependencies {
        let books: BookStore
        let recordings: RecordingStore
        let player: any VoicePlayer
        let write: WriteBookUseCase
        /// "Connect your AI", which belongs to another module. It gets the action that closes it.
        let connectAI: (_ onDone: @escaping () -> Void) -> AnyView

        public init(
            books: BookStore, recordings: RecordingStore, player: any VoicePlayer, write: WriteBookUseCase,
            connectAI: @escaping (_ onDone: @escaping () -> Void) -> AnyView
        ) {
            self.books = books
            self.recordings = recordings
            self.player = player
            self.write = write
            self.connectAI = connectAI
        }
    }

    let router = Router<BooksRoute>()
    @ObservationIgnored private let dependencies: Dependencies

    public init(dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    public func makeBook(from recordings: [Recording.ID]) {
        router.reset(to: [])
        router.present(.newBook(recordings))
    }

    public func add(_ recordings: [Recording.ID], to book: Book.ID) {
        router.reset(to: [.book(book)])
        router.present(.writing(.add(recordings, to: book)))
    }

    func root() -> some View {
        ShelfView(
            store: dependencies.books, onOpen: { [weak self] in self?.router.push(.book($0)) },
            onNew: { [weak self] in self?.router.present(.newBook([])) }
        )
    }

    @ViewBuilder
    func view(for route: BooksRoute) -> some View {
        switch route {
        case .book(let id):
            BookView(viewModel: BookViewModel(
                id: id, books: dependencies.books, recordings: dependencies.recordings,
                outputs: .init(
                    onRead: { [weak self] in self?.router.presentFullScreen(.reader(id)) },
                    onEditDetails: { [weak self] in self?.router.present(.details(id)) },
                    onWrite: { [weak self] in self?.router.present(.writing($0)) },
                    onDeleted: { [weak self] in self?.router.pop() }
                )
            ))
        case .newBook(let recordings): details(of: nil, recordings: recordings)
        case .details(let id): details(of: id, recordings: [])
        case .writing(let job):
            NavigationStack {
                WritingView(
                    viewModel: WritingViewModel(
                        job: job, books: dependencies.books, recordings: dependencies.recordings,
                        write: dependencies.write, onDone: { [weak self] in self?.router.dismiss() }
                    ),
                    connectAI: dependencies.connectAI
                )
            }
        case .reader(let id):
            ReaderView(viewModel: ReaderViewModel(
                id: id, books: dependencies.books, recordings: dependencies.recordings, player: dependencies.player,
                onClose: { [weak self] in self?.router.dismiss() }
            ))
        }
    }

    private func details(of id: Book.ID?, recordings: [Recording.ID]) -> some View {
        NavigationStack {
            BookDetailsView(viewModel: BookDetailsViewModel(
                id: id, recordingCount: recordings.count, books: dependencies.books,
                onCancel: { [weak self] in self?.router.dismiss() },
                onSaved: { [weak self] book in self?.saved(book, isNew: id == nil, recordings: recordings) }
            ))
        }
    }

    private func saved(_ book: Book.ID, isNew: Bool, recordings: [Recording.ID]) {
        router.dismiss()
        guard isNew else { return }
        router.push(.book(book))
        if !recordings.isEmpty { router.present(.writing(.add(recordings, to: book))) }
    }
}
