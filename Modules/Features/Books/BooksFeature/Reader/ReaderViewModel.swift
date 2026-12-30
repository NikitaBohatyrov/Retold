import Domain
import Library
import Observation
import Publishing
import UIKit

@Observable
final class ReaderViewModel {
    struct Outputs {
        var onEditDetails: () -> Void
        var onWrite: (WritingJob) -> Void
        var onTalk: () -> Void
        var onPrint: () -> Void
        var onClose: () -> Void
    }

    /// Goes false to close the cover. The screen leaves once it is shut.
    private(set) var isOpen = true

    var isShowingError = false
    private(set) var error = ""

    /// Where the book is open, which is where it opens next time.
    let bookmark: Bookmark

    @ObservationIgnored private let id: Book.ID
    @ObservationIgnored private let books: BookStore
    @ObservationIgnored private let recordings: RecordingStore
    @ObservationIgnored private let player: any VoicePlayer
    @ObservationIgnored private let outputs: Outputs

    init(
        id: Book.ID, books: BookStore, recordings: RecordingStore, player: any VoicePlayer, bookmark: Bookmark,
        outputs: Outputs
    ) {
        self.id = id
        self.books = books
        self.recordings = recordings
        self.player = player
        self.bookmark = bookmark
        self.outputs = outputs
    }

    var book: Book? { books[id] }
    var photo: UIImage? { photoData.flatMap(UIImage.init(data:)) }
    var photoData: Data? { books.photos[id] }

    var chapters: [Act] { book?.acts.filter { !$0.passages.isEmpty } ?? [] }

    /// The chapter the page in view belongs to.
    var chapter: Act? {
        chapters.first { act in act.passages.contains { $0.id == bookmark.place?.passage } } ?? chapters.first
    }

    /// Recordings with words that this book has not used yet.
    var unusedRecordings: [Recording] {
        let used = Set(book?.recordingIDs ?? [])
        return recordings.recordings.filter { !used.contains($0.id) && !$0.transcript.isEmpty }
    }

    func voice() -> BookPageView.Voice {
        .init(playing: player.playing, canPlay: canPlay) { id in
            Task { await self.toggle(id) }
        }
    }

    func canPlay(_ id: Passage.ID) -> Bool { source(of: id) != nil }

    func toggle(_ id: Passage.ID) async {
        if player.playing == id { return player.stop() }
        guard let source = source(of: id) else { return }
        do {
            let url = try await recordings.audioURL(for: source.recordingID)
            try player.play(id, from: url, start: source.start, end: source.end)
        } catch {
            self.error = DomainError(error, otherwise: .notPlayed).explanation
            isShowingError = true
        }
    }

    func turn(to chapter: Act) {
        if let first = chapter.passages.first { bookmark.turn(to: first.id) }
    }

    func add(_ recording: Recording.ID) {
        player.stop()
        outputs.onWrite(.add([recording], to: id))
    }

    func retell(in tone: Tone) {
        guard let chapter else { return }
        player.stop()
        outputs.onWrite(.retell(chapter.id, of: id, in: tone))
    }

    func editDetails() { outputs.onEditDetails() }
    func talk() {
        player.stop()
        outputs.onTalk()
    }

    func print() { outputs.onPrint() }

    func close() {
        player.stop()
        isOpen = false
    }

    func closed() { outputs.onClose() }

    /// The first telling of a passage that is still there to hear.
    private func source(of id: Passage.ID) -> Passage.Source? {
        book?.passages.first { $0.id == id }?.sources.first { recordings[$0.recordingID] != nil }
    }
}
