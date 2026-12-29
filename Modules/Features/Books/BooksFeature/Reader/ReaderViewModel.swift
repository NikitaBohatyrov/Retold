import Domain
import Library
import Observation
import Publishing
import UIKit

@Observable
final class ReaderViewModel {
    private(set) var pages: [BookPage] = []
    private(set) var style: PageStyle?
    private(set) var isSpread = false
    /// Counts the layouts.
    private(set) var layoutID = 0
    /// The page in view, or the left one of a spread.
    var current = 0

    let book: Book
    let photo: UIImage?
    @ObservationIgnored private let recordings: RecordingStore
    @ObservationIgnored private let player: any VoicePlayer
    @ObservationIgnored private let onClose: () -> Void

    init(
        id: Book.ID, books: BookStore, recordings: RecordingStore, player: any VoicePlayer,
        onClose: @escaping () -> Void
    ) {
        book = books[id] ?? Book(title: "")
        photo = books.photos[id].flatMap(UIImage.init(data:))
        self.recordings = recordings
        self.player = player
        self.onClose = onClose
    }

    var playing: Passage.ID? { player.playing }

    /// Lays the book out again for a new page size, and stays at the passage that was open.
    func layOut(style: PageStyle, isSpread: Bool) async {
        guard style != self.style || isSpread != self.isSpread else { return }
        let laidOut = await Paginator(style: style).pages(of: book, asSpread: isSpread)
        guard !Task.isCancelled else { return }
        let place = place(in: laidOut, isSpread: isSpread)
        self.style = style
        self.isSpread = isSpread
        pages = laidOut
        current = place
        layoutID += 1
    }

    func canPlay(_ id: Passage.ID) -> Bool {
        source(of: id).map { recordings[$0.recordingID] != nil } ?? false
    }

    func toggle(_ id: Passage.ID) async {
        if player.playing == id { return player.stop() }
        guard let source = source(of: id), let url = try? await recordings.audioURL(for: source.recordingID) else {
            return
        }
        // A missing file leaves the passage silent. The text is still there to read.
        try? player.play(id, from: url, start: source.start, end: source.end)
    }

    func close() {
        player.stop()
        onClose()
    }

    private func source(of id: Passage.ID) -> Passage.Source? {
        book.passages.first { $0.id == id }?.source
    }

    private func place(in laidOut: [BookPage], isSpread: Bool) -> Int {
        let open = pages.indices.contains(current) ? pages[current...].prefix(self.isSpread ? 2 : 1) : []
        let passage = open.flatMap(\.passageIDs).first
        let index = passage.flatMap { id in laidOut.firstIndex { $0.passageIDs.contains(id) } } ?? 0
        return isSpread ? index - index % 2 : index
    }
}
