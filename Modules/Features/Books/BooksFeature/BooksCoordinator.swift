import Domain
import Library
import Navigation
import SwiftUI

/// The books flow: the shelf, and a book to read, write into and print.
@Observable
public final class BooksCoordinator {
    public struct Dependencies {
        let books: BookStore
        let recordings: RecordingStore
        let player: any VoicePlayer
        let write: WriteBookUseCase
        /// "AI Connect", which belongs to another module. It gets the action that closes it.
        let connectAI: (_ onDone: @escaping () -> Void) -> AnyView
        /// A chat with the reader's AI, which belongs to the same module.
        let chat: (ChatSetup, @escaping ChatToolHandler) -> AnyView

        public init(
            books: BookStore, recordings: RecordingStore, player: any VoicePlayer, write: WriteBookUseCase,
            connectAI: @escaping (_ onDone: @escaping () -> Void) -> AnyView,
            chat: @escaping (ChatSetup, @escaping ChatToolHandler) -> AnyView
        ) {
            self.books = books
            self.recordings = recordings
            self.player = player
            self.write = write
            self.connectAI = connectAI
            self.chat = chat
        }
    }

    let router = Router<BooksRoute>()
    /// What the open book presents over itself.
    let readerRouter = Router<BooksRoute>()
    @ObservationIgnored private let dependencies: Dependencies
    @ObservationIgnored private let places = ReadingPlaces()
    /// What opens once the screen on top has gone. Two screens cannot change places in one step.
    @ObservationIgnored private var next: BooksRoute?

    public init(dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    public func makeBook(from recordings: [Recording.ID]) {
        router.present(.newBook(recordings))
    }

    public func add(_ recordings: [Recording.ID], to book: Book.ID) {
        router.presentFullScreen(.writing(.add(recordings, to: book)))
    }

    func openSample() async throws {
        try await SampleBook.open(in: dependencies.books, with: dependencies.recordings)
        router.presentFullScreen(.reader(SampleBook.id))
    }

    func showNext() {
        guard let next else { return }
        self.next = nil
        router.presentFullScreen(next)
    }

    func root(covers: Namespace.ID) -> some View {
        ShelfView(
            store: dependencies.books, covers: covers,
            onOpen: { [weak self] in self?.router.presentFullScreen(.reader($0)) },
            onEditDetails: { [weak self] in self?.router.present(.details($0)) },
            onNew: { [weak self] in self?.makeBook(from: []) },
            onOpenAI: { [weak self] in self?.router.present(.aiConnect) },
            onOpenSample: { [weak self] in try await self?.openSample() }
        )
    }

    @ViewBuilder
    func view(for route: BooksRoute, covers: Namespace.ID) -> some View {
        switch route {
        case .newBook(let recordings): details(of: nil, recordings: recordings)
        case .details(let id): details(of: id, recordings: [])
        case .writing(let job): writing(job)
        case .reader(let id): reader(id).navigationTransition(.zoom(sourceID: id, in: covers))
        case .talking(let id): talk(about: id)
        case .aiConnect: NavigationStack { aiConnect() }
        case .printing(let id):
            if let book = dependencies.books[id] {
                PrintPreview(
                    book: book, photo: dependencies.books.photos[id], place: places[id].place,
                    onClose: { [weak self] in self?.dismissTop() }
                )
            }
        }
    }

    func aiConnect() -> AnyView {
        dependencies.connectAI { [weak self] in self?.dismissTop() }
    }

    private func reader(_ id: Book.ID) -> some View {
        ReaderView(viewModel: ReaderViewModel(
            id: id, books: dependencies.books, recordings: dependencies.recordings, player: dependencies.player,
            bookmark: places[id],
            outputs: .init(
                onEditDetails: { [weak self] in self?.readerRouter.present(.details(id)) },
                onWrite: { [weak self] in self?.readerRouter.presentFullScreen(.writing($0)) },
                onTalk: { [weak self] in self?.readerRouter.present(.talking(id)) },
                onPrint: { [weak self] in self?.readerRouter.presentFullScreen(.printing(id)) },
                onClose: { [weak self] in self?.router.dismiss() }
            )
        ))
    }

    @ViewBuilder private func talk(about id: Book.ID) -> some View {
        if let book = dependencies.books[id] {
            TalkView(
                viewModel: TalkViewModel(
                    book: book, books: dependencies.books, recordings: dependencies.recordings,
                    write: dependencies.write, onDone: { [weak self] in self?.written(id, changed: $0) }
                ),
                chat: dependencies.chat
            )
        }
    }

    private func writing(_ job: WritingJob) -> some View {
        WritingView(
            viewModel: WritingViewModel(
                job: job, books: dependencies.books, recordings: dependencies.recordings, write: dependencies.write,
                onDone: { [weak self] in self?.written(job.bookID, changed: $0) }
            ),
            connectAI: dependencies.connectAI
        )
    }

    /// Opens the book at what was written, unless it is open already.
    func written(_ book: Book.ID, changed: Passage.ID?) {
        if let changed {
            places[book].turn(to: changed)
            if router.cover != .reader(book) { next = .reader(book) }
        }
        dismissTop()
    }

    /// A new book opens, or gets its first stories written into it.
    func saved(_ book: Book.ID, isNew: Bool, from recordings: [Recording.ID]) {
        if isNew { next = recordings.isEmpty ? .reader(book) : .writing(.add(recordings, to: book)) }
        dismissTop()
    }

    private func details(of id: Book.ID?, recordings: [Recording.ID]) -> some View {
        NavigationStack {
            BookDetailsView(viewModel: BookDetailsViewModel(
                id: id, recordingCount: recordings.count, books: dependencies.books,
                onCancel: { [weak self] in self?.dismissTop() },
                onSaved: { [weak self] in self?.saved($0, isNew: id == nil, from: recordings) }
            ))
        }
    }

    private func dismissTop() {
        let isOverReader = readerRouter.sheet != nil || readerRouter.cover != nil
        (isOverReader ? readerRouter : router).dismiss()
    }
}
