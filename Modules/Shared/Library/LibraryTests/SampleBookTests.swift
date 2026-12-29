import AVFoundation
import Domain
import Foundation
import PreviewSupport
import Testing
@testable import Library

struct SampleBookTests {
    private let repository = InMemoryRecordingRepository()
    private let books = BookStore(repository: InMemoryBookRepository())
    private let recordings: RecordingStore

    init() {
        recordings = RecordingStore(repository: repository, process: ProcessRecordingUseCase(
            repository: repository, transcriber: PlayedTranscriber(), digester: PlayedDigester()
        ))
    }

    /// Nothing is left to do for the speech model, whose download nobody asked for here.
    @Test func itsStoriesAreThereToHearAndOneIsLeftToAdd() async throws {
        try await SampleBook.open(in: books, with: recordings)

        #expect(recordings.queue.isEmpty)
        let book = try #require(books[SampleBook.id])
        #expect(recordings.recordings.map(\.id) == [SampleBook.boat, SampleBook.bakery, SampleBook.lighthouse])
        #expect(recordings.recordings.allSatisfy { $0.stage == .ready })
        #expect(!book.usedRecordingIDs.contains(SampleBook.boat))
        #expect(book.passages.allSatisfy { !$0.sources.isEmpty })
        #expect(book.usedRecordingIDs.allSatisfy { recordings[$0] != nil })
    }

    /// Someone may have deleted the book, or one of its recordings, and look again.
    @Test func openingItAgainBringsBackOnlyWhatIsMissing() async throws {
        try await SampleBook.open(in: books, with: recordings)
        try await books.delete(SampleBook.id)
        try await recordings.delete([SampleBook.bakery])

        try await SampleBook.open(in: books, with: recordings)

        #expect(books.books.count == 1)
        #expect(recordings.recordings.count == 3)
        #expect(await repository.recordings().count == 3)
    }

    @Test func everyPassageIsTakenFromWhatWasSaidThen() throws {
        for passage in SampleBook.book.passages {
            let source = try #require(passage.source)
            let story = try #require(SampleBook.stories.first { $0.recording.id == source.recordingID })
            let lines = story.recording.transcript.filter { $0.end > source.start && $0.start < source.end }
            // Nothing is cut off at either end, and the last line is still inside the recording.
            #expect(try #require(lines.first).start >= source.start)
            #expect(try #require(lines.last).end <= source.end)
        }
    }

    @Test func theSoundsAreAsLongAsTheirTranscripts() throws {
        for (recording, sound) in SampleBook.stories {
            let url = try #require(SampleBook.sound(sound))
            let file = try AVAudioFile(forReading: url)
            let length = Double(file.length) / file.fileFormat.sampleRate
            #expect(abs(length - recording.duration) < 0.3, "\(sound) lasts \(length)")
            #expect((recording.transcript.last?.end ?? 0) <= length + 0.1)
        }
    }

    @Test func aSampleThatDoesNotFitLeavesNothingBehind() async throws {
        await repository.failSaves(with: CocoaError(.fileWriteOutOfSpace))

        await #expect(throws: DomainError.diskFull) { try await SampleBook.open(in: books, with: recordings) }

        #expect(recordings.recordings.isEmpty)
        #expect(books.books.isEmpty)
    }
}
