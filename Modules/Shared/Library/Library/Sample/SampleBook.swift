import Domain
import Foundation

/// A finished book to look at before telling a story of one's own: two chapters by the invented Marta Vale, with the
/// recordings they came from. A third recording is not in the book yet, so that it can be worked in.
///
/// The voice was made with ElevenLabs. The app says so wherever it can be heard.
public enum SampleBook {
    public static let id = "b-sample"
    static let lighthouse = "r-sample-lighthouse"
    static let bakery = "r-sample-bakery"
    static let boat = "r-sample-boat"

    public static func isTold(in recording: Recording.ID) -> Bool {
        [lighthouse, bakery, boat].contains(recording)
    }

    /// Puts the book on the shelf and its recordings into the list. What is left of an earlier visit stays as it is.
    public static func open(in books: BookStore, with recordings: RecordingStore) async throws {
        try await recordings.load()
        for (recording, sound) in stories where recordings[recording.id] == nil {
            guard let sound = self.sound(sound) else { throw DomainError.notFound }
            try await recordings.add(recording, sound: sound)
        }
        try await books.load()
        if books[id] == nil { try await books.save(book) }
    }

    static func sound(_ name: String) -> URL? { Bundle.module.url(forResource: name, withExtension: "aac") }

    // MARK: - The recordings

    static var stories: [(recording: Recording, sound: String)] {
        [
            (told(lighthouse, daysAgo: 3, seconds: 58.8, lighthouseWords, about: RecordingDigest(
                title: "The night of the fog", summary: """
                Summers with a grandfather who kept the light at Carrow Point, and the night his horn was broken and \
                Marta rang the bell until morning.
                """, people: ["Grandfather", "Elio"], places: ["Carrow Point"], moments: [
                    .init(time: 10, label: "Counting the steps out loud"),
                    .init(time: 22, label: "The horn breaks in the fog"),
                    .init(time: 43, label: "A fisherman with a bucket of mackerel"),
                ]
            )), "lighthouse"),
            (told(bakery, daysAgo: 2, seconds: 44.7, bakeryWords, about: RecordingDigest(
                title: "Four in the morning at the bakery", summary: """
                Marta’s first job at sixteen, a batch of bread without salt, and the woman who taught her to listen \
                to a loaf.
                """, people: ["Mrs. Halloran"], places: ["The bakery on Quay Street"], moments: [
                    .init(time: 9, label: "Tiny, and everybody was afraid of her"),
                    .init(time: 17, label: "The day without salt"),
                    .init(time: 31, label: "How to listen to a loaf"),
                ]
            )), "bakery"),
            // Its transcript is there as well, or a look at a sample would download the speech model.
            (told(boat, daysAgo: 1, seconds: 51.6, boatWords, about: RecordingDigest(
                title: "The boat with no name", summary: """
                How Marta and her brother Elio repaired a wreck over one winter on crooked bread and tea, and why they \
                never agreed on what to call it.
                """, people: ["Elio", "Old Tomas", "Mrs. Halloran"], places: ["The fish market"], moments: [
                    .init(time: 7, label: "A wreck behind the fish market"),
                    .init(time: 23, label: "Mrs. Halloran’s crooked loaves"),
                    .init(time: 45, label: "In April it floated"),
                ]
            )), "boat"),
        ]
    }

    private static let lighthouseWords: [TranscriptLine] = [
        line(0, 2.6, "My grandfather kept the light at Carrow Point."),
        line(2.9, 9, """
        My mother sent us there every summer, me and my brother Elio, with one suitcase between the two of us.
        """),
        line(9.6, 17.8, """
        There were a hundred and twelve steps to the top, and he made us count them out loud, every single one, so \
        that he would always know where we were.
        """),
        line(18.4, 21.2, "If the counting stopped, he came looking."),
        line(22, 25.1, "But the night I want to tell you about is the night of the fog."),
        line(25.6, 28.3, "The horn had broken, and you couldn't see your own hand."),
        line(28.9, 30.6, "Elio was asleep."),
        line(30.7, 34.8, "And my grandfather looked at me and said, \u{201C}Tonight, you can be useful.\u{201D}"),
        line(35.2, 36.6, "So I rang the bell."),
        line(37, 40.6, "Every two minutes, until morning, with both hands on the rope."),
        line(41.1, 42.5, "I was nine years old."),
        line(43.2, 46.9, "When it got light, a fisherman came up the path with a bucket of mackerel."),
        line(47, 50.1, "He said, \u{201C}I heard you, so I knew where the rocks were.\u{201D}"),
        line(50.6, 52.7, "And my grandfather didn't say anything."),
        line(53.2, 54.8, "He just put his hand on my head."),
        line(55.3, 58.8, "I have never been so proud of anything since."),
    ]

    private static let bakeryWords: [TranscriptLine] = [
        line(0, 3.5, "I was sixteen when I started at the bakery on Quay Street."),
        line(3.6, 8.3, """
        You had to be there at four in the morning, and in winter that is still the middle of the night.
        """),
        line(8.8, 10.3, "Mrs. Halloran ran it."),
        line(10.4, 13.1, "She was tiny, and everybody was afraid of her."),
        line(13.4, 16.2, "The delivery men, the priest, everybody."),
        line(17.1, 20.6, "In my first week I forgot the salt. The whole batch."),
        line(20.9, 23.6, "And people came back all day long to complain."),
        line(23.7, 26.2, "I thought, that's it, I'm finished here."),
        line(26.7, 30.9, """
        But she only laughed, and she said, \u{201C}Well, now they know what they are paying for.\u{201D}
        """),
        line(31.4, 36.6, """
        She taught me to knock on the bottom of a loaf, and listen. When it's done, it sounds hollow.
        """),
        line(37, 39.1, "If it isn't, it sounds like nothing at all."),
        line(39.5, 41.5, "I still do it. Every loaf."),
        line(42, 44.7, "My children think I'm checking whether somebody is home."),
    ]

    private static let boatWords: [TranscriptLine] = [
        line(0, 1.9, "So, the boat."),
        line(2.1, 6.1, "The boat never had a name. That's the thing everybody asks about."),
        line(6.6, 11.6, "Elio found it under a tarpaulin behind the fish market. Half the planks were gone."),
        line(11.7, 16.8, """
        He paid Old Tomas two bottles of plum brandy for it, and a promise to take him out in it one day.
        """),
        line(17.4, 22.4, "We worked on it every evening that winter. I held the lamp, and he swore at the wood."),
        line(23, 27.4, """
        I was still at the bakery then, and Mrs. Halloran used to give me the loaves that came out wrong.
        """),
        line(27.9, 32.3, """
        She never said what for. She just said, \u{201C}That brother of yours looks thin.\u{201D}
        """),
        line(32.5, 36.5, "So that's what we lived on, crooked bread, and tea out of a flask."),
        line(37.2, 38.9, "I wanted to call it Swallow."),
        line(39, 44.5, """
        He wanted to call it after a girl. And neither of us would give in, so it stayed without a name.
        """),
        line(45.1, 51.6, """
        In April we put it in the water. And it floated. And we were so surprised that nobody thought to cheer.
        """),
    ]

    // MARK: - The book

    static var book: Book {
        Book(
            id: id, title: "The Harbour Years", author: "Marta Vale", recordingIDs: [lighthouse, bakery], acts: [
                Act(id: "a-sample-light", title: "A hundred and twelve steps", passages: [
                    passage("p-sample-steps", lighthouse, 0, 22, """
                    My grandfather kept the light at Carrow Point. Every summer my mother sent us to him, my brother \
                    Elio and me, with one suitcase between the two of us.

                    There were a hundred and twelve steps to the top, and he made us count them out loud, every single \
                    one, so that he would always know where we were. If the counting stopped, he came looking.
                    """),
                    passage("p-sample-fog", lighthouse, 22, 43, """
                    Then there was the night of the fog. The horn had broken, and you couldn’t see your own hand. Elio \
                    was asleep. My grandfather looked at me and said, “Tonight, you can be useful.”

                    So I rang the bell. Every two minutes, until morning, with both hands on the rope. I was nine \
                    years old.
                    """),
                    passage("p-sample-morning", lighthouse, 43, 59, """
                    When it got light, a fisherman came up the path with a bucket of mackerel. “I heard you,” he said, \
                    “so I knew where the rocks were.”

                    My grandfather said nothing. He just put his hand on my head, and I have never been so proud of \
                    anything since.
                    """),
                ]),
                Act(id: "a-sample-bread", title: "Bread at four", passages: [
                    passage("p-sample-bakery", bakery, 0, 17, """
                    I was sixteen when I started at the bakery on Quay Street. You had to be there at four in the \
                    morning, and in winter that is still the middle of the night.

                    Mrs. Halloran ran it. She was tiny, and everybody was afraid of her: the delivery men, the priest, \
                    everybody.
                    """),
                    passage("p-sample-salt", bakery, 17, 31, """
                    In my first week I forgot the salt, in the whole batch, and people came back all day long to \
                    complain. That’s it, I thought, I’m finished here. But she only laughed. “Well,” she said, “now \
                    they know what they are paying for.”
                    """),
                    passage("p-sample-loaf", bakery, 31, 45, """
                    She taught me to knock on the bottom of a loaf, and listen. When it’s done, it sounds hollow. If \
                    it isn’t, it sounds like nothing at all.

                    I still do it, with every loaf. My children think I’m checking whether somebody is home.
                    """),
                ]),
            ]
        )
    }

    private static func told(
        _ id: String, daysAgo: Double, seconds: Double, _ words: [TranscriptLine], about digest: RecordingDigest
    ) -> Recording {
        var recording = Recording(id: id, createdAt: day(daysAgo), duration: seconds, language: "en-GB")
        recording.transcript = words
        recording.digest = digest
        recording.stage = .ready
        return recording
    }

    private static func line(_ start: Double, _ end: Double, _ text: String) -> TranscriptLine {
        TranscriptLine(start: start, end: end, text: text)
    }

    private static func passage(
        _ id: String, _ recording: String, _ start: Double, _ end: Double, _ text: String
    ) -> Passage {
        Passage(id: id, source: .init(recordingID: recording, start: start, end: end), text: text)
    }

    private static func day(_ daysAgo: Double) -> Date { .now.addingTimeInterval(-86_400 * daysAgo) }
}
