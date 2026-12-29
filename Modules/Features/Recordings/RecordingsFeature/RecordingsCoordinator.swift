import Domain
import Library
import Navigation
import SwiftUI

/// The recordings flow: the list, a recording and the recorder.
@Observable
public final class RecordingsCoordinator {
    public struct Dependencies {
        let recordings: RecordingStore
        let books: BookStore
        let recorder: any VoiceRecorder
        let player: any VoicePlayer
        let languages: () async -> [String]

        public init(
            recordings: RecordingStore, books: BookStore, recorder: any VoiceRecorder, player: any VoicePlayer,
            languages: @escaping () async -> [String]
        ) {
            self.recordings = recordings
            self.books = books
            self.recorder = recorder
            self.player = player
            self.languages = languages
        }
    }

    public struct Outputs {
        let onMakeBook: ([Recording.ID]) -> Void
        let onAddToBook: ([Recording.ID], Book.ID) -> Void

        public init(
            onMakeBook: @escaping ([Recording.ID]) -> Void, onAddToBook: @escaping ([Recording.ID], Book.ID) -> Void
        ) {
            self.onMakeBook = onMakeBook
            self.onAddToBook = onAddToBook
        }
    }

    /// Whether recordings are being picked, when nothing else should cover the bottom of the screen.
    public private(set) var isSelecting = false
    let router = Router<RecordingsRoute>()
    @ObservationIgnored private let dependencies: Dependencies
    @ObservationIgnored private let outputs: Outputs

    public init(dependencies: Dependencies, outputs: Outputs) {
        self.dependencies = dependencies
        self.outputs = outputs
    }

    public func record() {
        router.presentFullScreen(.recorder)
    }

    func root() -> some View {
        RecordingsView(viewModel: RecordingsViewModel(
            store: dependencies.recordings, books: dependencies.books,
            outputs: .init(
                onRecord: { [weak self] in self?.record() },
                onOpen: { [weak self] in self?.router.push(.detail($0)) },
                onMakeBook: outputs.onMakeBook, onAddToBook: outputs.onAddToBook,
                onSelecting: { [weak self] in self?.isSelecting = $0 }
            )
        ))
    }

    @ViewBuilder
    func view(for route: RecordingsRoute) -> some View {
        switch route {
        case .detail(let id):
            RecordingDetailView(viewModel: RecordingDetailViewModel(
                id: id, store: dependencies.recordings, books: dependencies.books, player: dependencies.player,
                onMakeBook: { [outputs] in outputs.onMakeBook([$0]) }
            ))
        case .recorder:
            NavigationStack {
                RecorderView(viewModel: RecorderViewModel(
                    recorder: dependencies.recorder, store: dependencies.recordings,
                    loadLanguages: dependencies.languages, onDone: { [weak self] in self?.router.dismiss() }
                ))
            }
        }
    }
}
