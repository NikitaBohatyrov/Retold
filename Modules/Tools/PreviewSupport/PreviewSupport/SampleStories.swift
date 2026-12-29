import Domain
import Foundation

#if DEBUG
/// The stories of an invented person, for previews and `-mock` launches.
public enum SampleStories {
    public static let recordings: [Recording] = [
        recording("r-boat", daysAgo: 1, minutes: 9, title: "The boat with no name", summary: """
        How Marta and her brother Elio repaired a wreck over one winter, and why they never agreed on what to call it.
        """, people: ["Elio", "Old Tomas"], places: ["The slipway"], lines: [
            "So the boat. The boat never had a name, that is the thing everyone asks about.",
            "Elio found it under a tarpaulin behind the fish market. Half the planks were gone.",
            "He paid Old Tomas with two bottles of plum brandy and a promise to take him out in it.",
            "We worked on it every evening that winter. I held the lamp and he swore at the wood.",
            "I wanted to call it Swallow. He wanted to call it after a girl. So it stayed without a name.",
            "In April we put it in the water and it floated. We were so surprised that nobody thought to cheer.",
        ]),
        recording("r-bakery", daysAgo: 2, minutes: 11, title: "Four in the morning at the bakery", summary: """
        Marta's first job at sixteen, the heat of the ovens, and the woman who taught her to listen to bread.
        """, people: ["Mrs. Halloran"], places: ["Bakery on Quay Street"], lines: [
            "I was sixteen when I started at the bakery on Quay Street. You had to be there at four.",
            "Mrs. Halloran ran it. She was tiny and everybody was afraid of her.",
            "She taught me to knock on the bottom of a loaf and listen. It sounds hollow when it is done.",
            "I still do it. My children think I am checking whether somebody is home.",
        ]),
        recording("r-lighthouse", daysAgo: 3, minutes: 8, title: "Grandfather's lighthouse", summary: """
        Summers with a grandfather who kept the light, his rules about the stairs, and the night of the fog.
        """, people: ["Grandfather"], places: ["Lighthouse at Carrow Point"], lines: [
            "My grandfather kept the light at Carrow Point.",
            "A hundred and twelve steps. He made us count them out loud so he would know where we were.",
            "The night of the fog he let me stay up. He said, tonight you can be useful.",
            "I rang the bell every two minutes until morning. I was nine. I have never been so proud.",
        ]),
    ]

    public static let book = Book(
        id: "b-harbour", title: "The Harbour Years", author: "Marta Vale", tone: .warm, cover: .oxblood,
        createdAt: .now.addingTimeInterval(-86_400), recordingIDs: ["r-lighthouse", "r-bakery"], acts: [
            Act(id: "a-light", title: "A hundred and twelve steps", passages: [
                passage("p-stairs", "r-lighthouse", 0, 150, when: nil, """
                My grandfather kept the light at Carrow Point. There were a hundred and twelve steps to the top, and he \
                made us count them out loud, every one, so that he would always know where we were.

                If the counting stopped, he came looking.
                """),
                passage("p-fog", "r-lighthouse", 150, 470, when: nil, """
                On the night of the fog he let me stay up. “Tonight,” he said, “you can be useful.”

                So I rang the bell. Every two minutes, until morning, with both hands on the rope. I was nine years \
                old, and I have never been so proud of anything since.
                """),
            ]),
            Act(id: "a-bread", title: "Bread at four", passages: [
                passage("p-bakery", "r-bakery", 0, 260, when: nil, """
                At sixteen I started at the bakery on Quay Street, where the day began at four. Mrs. Halloran ran it. \
                She was tiny, and everybody was afraid of her.
                """),
                passage("p-loaf", "r-bakery", 260, 640, when: nil, """
                She taught me to knock on the bottom of a loaf and listen. When it is done, it sounds hollow.

                I still do it. My children think I am checking whether somebody is home.
                """),
            ]),
        ]
    )

    /// Works the boat story in as a new act and adds a line to the bakery, slowly enough to see it happen.
    @MainActor
    public static func assistant(pace: Duration = .seconds(1)) -> PlayedWritingAssistant {
        PlayedWritingAssistant { task, onTool in
            try await Task.sleep(for: pace)
            guard task.prompt.contains("rec:r-boat") else { return "Done" }
            let act = try onTool("add_act", ToolArguments(["title": "The boat with no name"]))
            let id = act.split { !$0.isLetter && !$0.isNumber && $0 != "-" }.last.map(String.init) ?? ""
            _ = try onTool("add_passage", ToolArguments([
                "act": id, "recording": "r-boat", "from": "00:00", "to": "04:30", "text": """
                Everyone asks about the name of the boat. It never had one.

                Elio found it under a tarpaulin behind the fish market with half its planks gone. He paid Old Tomas \
                two bottles of plum brandy, and a promise to take him out in it.
                """,
            ]))
            _ = try onTool("add_passage", ToolArguments([
                "act": id, "recording": "r-boat", "from": "04:30", "to": "09:00", "text": """
                We worked on it every evening that winter. I held the lamp and he swore at the wood. I wanted to call \
                it Swallow. He wanted to name it after a girl. In April we put it in the water, and it floated, and we \
                were so surprised that nobody thought to cheer.
                """,
            ]))
            return "Done"
        }
    }

    private static func passage(
        _ id: String, _ recording: String, _ start: Double, _ end: Double, when: String?, _ text: String
    ) -> Passage {
        Passage(id: id, source: .init(recordingID: recording, start: start, end: end), when: when, text: text)
    }

    private static func recording(
        _ id: String, daysAgo: Double, minutes: Double, title: String, summary: String, people: [String],
        places: [String], lines: [String]
    ) -> Recording {
        let duration = minutes * 60
        let step = duration / Double(lines.count)
        var recording = Recording(
            id: id, createdAt: .now.addingTimeInterval(-86_400 * daysAgo), duration: duration, language: "en-GB"
        )
        recording.transcript = lines.enumerated().map { index, text in
            TranscriptLine(start: Double(index) * step, end: Double(index + 1) * step - 2, text: text)
        }
        recording.digest = RecordingDigest(
            title: title, summary: summary, people: people, places: places,
            moments: recording.transcript.map { .init(time: $0.start, label: BookContext.opening($0.text, words: 6)) }
        )
        recording.stage = .ready
        return recording
    }
}
#endif
