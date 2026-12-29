import Domain
import Foundation
import Testing

struct RecordingTests {
    @Test func aRecordingOfAnEarlierVersionCanStillBeRead() throws {
        let kept = """
        {"id":"r-old","createdAt":0,"duration":12,"language":"ru","stage":"transcribed",
        "transcript":[{"start":0,"end":2,"text":"Мы жили у моря."}]}
        """

        let recording = try JSONDecoder().decode(Recording.self, from: Data(kept.utf8))

        #expect(recording.transcript.map(\.text) == ["Мы жили у моря."])
        #expect(recording.goesOnByItself)
    }

    @Test(arguments: [DomainError.nothingHeard, .languageNotSupported, .transcriptionFailed, .notFound])
    func workThatFailedForGoodWaitsForTheReader(failure: DomainError) {
        var recording = Recording(duration: 60)
        recording.failure = failure
        #expect(!recording.goesOnByItself)
    }

    @Test func aFullDiskIsFoundInsideOtherErrors() {
        let full = NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))
        let wrapped = NSError(domain: "Model", code: 1, userInfo: [NSUnderlyingErrorKey: full])

        #expect(DomainError(wrapped, otherwise: .speechModelMissing) == .diskFull)
        #expect(DomainError(URLError(.notConnectedToInternet), otherwise: .speechModelMissing) == .speechModelMissing)
        #expect(DomainError(DomainError.nothingHeard, otherwise: .transcriptionFailed) == .nothingHeard)
    }
}
