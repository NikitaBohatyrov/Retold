import DesignSystem
import Domain
import Foundation
import Library
import Observation

@Observable
final class RecordingDetailViewModel {
    struct Line: Identifiable, Equatable {
        let id: String
        let start: Double
        let time: String
        let text: String
    }

    var isShowingError = false
    private(set) var error = ""

    @ObservationIgnored private let id: Recording.ID
    @ObservationIgnored private let store: RecordingStore
    @ObservationIgnored private let bookStore: BookStore
    @ObservationIgnored private let player: any VoicePlayer
    @ObservationIgnored private let onMakeBook: (Recording.ID) -> Void

    init(
        id: Recording.ID, store: RecordingStore, books: BookStore, player: any VoicePlayer,
        onMakeBook: @escaping (Recording.ID) -> Void
    ) {
        self.id = id
        self.store = store
        bookStore = books
        self.player = player
        self.onMakeBook = onMakeBook
    }

    private var recording: Recording? { store[id] }
    var title: String { recording?.displayTitle ?? "" }
    var summary: String { recording?.digest?.summary ?? "" }
    var people: String { recording?.digest?.people.formatted() ?? "" }
    var places: String { recording?.digest?.places.formatted() ?? "" }
    var isSample: Bool { SampleBook.isTold(in: id) }
    var books: [String] { bookStore.books(using: id).map(\.title) }
    var playing: String? { player.playing }
    var isPlayingAll: Bool { player.playing == id }

    var facts: String {
        guard let recording else { return "" }
        let day = recording.createdAt.formatted(date: .long, time: .omitted)
        return String(localized: "Told on \(day), \(recording.duration.clock) long")
    }

    var moments: [Line] {
        (recording?.digest?.moments ?? []).map { line("m", $0.time, $0.label) }
    }

    var paragraphs: [Line] {
        RecordingMaterial.paragraphs(recording?.transcript ?? []).map { line("t", $0.start, $0.text) }
    }

    func toggleAll() async { await toggle(id, from: 0) }
    func toggle(_ line: Line) async { await toggle(line.id, from: line.start) }
    func stop() { player.stop() }
    func makeBook() { onMakeBook(id) }

    private func toggle(_ playID: String, from start: Double) async {
        if player.playing == playID { return player.stop() }
        do {
            try player.play(playID, from: try await store.audioURL(for: id), start: start, end: nil)
        } catch {
            self.error = DomainError(error, otherwise: .notPlayed).explanation
            isShowingError = true
        }
    }

    private func line(_ prefix: String, _ start: Double, _ text: String) -> Line {
        Line(id: "\(prefix)-\(id)-\(start)", start: start, time: start.clock, text: text)
    }
}
