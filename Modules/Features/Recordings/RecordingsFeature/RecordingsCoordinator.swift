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
        let speech: SpeechSetup

        public init(
            recordings: RecordingStore, books: BookStore, recorder: any VoiceRecorder, player: any VoicePlayer,
            speech: SpeechSetup
        ) {
            self.recordings = recordings
            self.books = books
            self.recorder = recorder
            self.player = player
            self.speech = speech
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
        // A story that still plays would be heard in the new one.
        dependencies.player.stop()
        router.presentFullScreen(.recorder)
    }

    func root() -> some View {
        RecordingsView(viewModel: RecordingsViewModel(
            store: dependencies.recordings, books: dependencies.books, speech: dependencies.speech,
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
                    speech: dependencies.speech, onDone: { [weak self] in self?.router.dismiss() }
                ))
            }
        }
    }
}
