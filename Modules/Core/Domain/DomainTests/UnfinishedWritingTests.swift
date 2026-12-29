import Foundation
import PreviewSupport
import Testing
@testable import Domain

/// Writing that stops before it is done keeps what it has, and goes on from there.
@MainActor
struct UnfinishedWritingTests {
    private let stories = SampleStories.recordings

    @Test func aFailureKeepsTheRecordingsThatWereWorkedIn() async throws {
        let assistant = PlayedWritingAssistant { task, onTool in
            guard task.prompt.contains("rec:r-boat") else { throw WritingError.outOfCredit }
            _ = try onTool("add_act", ToolArguments(["title": "The boat"]))
            return "Done"
        }

        let draft = try await WriteBookUseCase(assistant: assistant).add(stories, to: Book(title: "New"))

        #expect(draft.book.recordingIDs == ["r-boat"])
        #expect(draft.unfinished == .init(reason: .outOfCredit, recordings: ["r-bakery", "r-lighthouse"]))
    }

    @Test func goingOnStartsWithTheRecordingThatFailed() async throws {
        let assistant = PlayedWritingAssistant { _, _ in "Done" }
        var book = Book(title: "New", recordingIDs: ["r-boat"])
        book.acts = [Act(id: "a-boat", title: "The boat")]

        let draft = try await WriteBookUseCase(assistant: assistant).add([stories[1], stories[2]], to: book)

        #expect(assistant.tasks.allSatisfy { !$0.prompt.contains("rec:r-boat") })
        #expect(assistant.tasks.count == 2)
        #expect(draft.unfinished == nil)
        #expect(draft.book.recordingIDs == ["r-boat", "r-bakery", "r-lighthouse"])
    }

    /// Half of the boat is in the book, and the person had one part of it taken out.
    @Test func whatThePersonTookOutIsNotWrittenAgainWithTheRest() async throws {
        let assistant = PlayedWritingAssistant { _, _ in "Done" }
        var book = SampleStories.book
        book.acts[0].passages.append(Passage(
            id: "p-brandy", source: .init(recordingID: "r-boat", start: 60, end: 120), text: "Two bottles."
        ))
        let write = WriteBookUseCase(assistant: assistant)
        let talk = BookTalk(book: book, recordings: stories, write: write)

        _ = try await talk.perform("remove_passage", ToolArguments(["id": "p-brandy"]))
        _ = try await talk.perform("remove_passage", ToolArguments(["id": "p-fog"]))
        // As it is after a relaunch.
        let kept = try ManuscriptCodec.book(from: ManuscriptCodec.markdown(talk.draft))
        _ = try await write.add([stories[0]], to: kept)

        // The lighthouse is all in the book, so nothing of it can come back by itself.
        #expect(kept.leftOut == [.init(recordingID: "r-boat", start: 60, end: 120)])
        let prompt = try #require(assistant.tasks.first?.prompt)
        #expect(prompt.contains("# Taken out by the person"))
        #expect(prompt.contains("01:00-02:00"))
    }

    @Test func anAnswerCutOffOnItsWayIsTakenUpAgain() async throws {
        var rounds = 0
        let assistant = PlayedWritingAssistant { _, onTool in
            rounds += 1
            guard rounds == 1 else { return "Done" }
            _ = try onTool("add_act", ToolArguments(["title": "The boat"]))
            throw WritingError.interrupted
        }

        let draft = try await WriteBookUseCase(assistant: assistant).add([stories[0]], to: Book(title: "New"))

        #expect(assistant.tasks.count == 2)
        #expect(draft.unfinished == nil)
    }

    @Test func nothingWrittenIsAFailureAndNotADraft() async {
        let assistant = PlayedWritingAssistant { _, _ in throw WritingError.offline }

        await #expect(throws: WritingError.offline) {
            try await WriteBookUseCase(assistant: assistant).add(stories, to: Book(title: "New"))
        }
    }

    @Test func aRecordingTooLongForOneTaskIsFinishedInTheNext() async throws {
        var rounds = 0
        let assistant = PlayedWritingAssistant { _, onTool in
            rounds += 1
            _ = try onTool("add_passage", ToolArguments([
                "act": "a-light", "text": "Part.",
                "recording": "r-boat", "from": "0\(rounds):00", "to": "0\(rounds):30",
            ]))
            if rounds == 1 { throw WritingError.unfinished }
            return "Done"
        }

        let draft = try await WriteBookUseCase(assistant: assistant).add([stories[0]], to: SampleStories.book)

        #expect(assistant.tasks.count == 2)
        #expect(!assistant.tasks[0].prompt.contains("Already written from this recording"))
        #expect(assistant.tasks[1].prompt.contains("Already written from this recording"))
        #expect(assistant.tasks[1].prompt.contains("01:00-01:30"))
        #expect(draft.unfinished == nil)
        #expect(draft.changes.count == 2)
    }

    @Test func anAIThatGetsNoFurtherIsNotAskedForever() async throws {
        let assistant = PlayedWritingAssistant { _, _ in throw WritingError.unfinished }

        await #expect(throws: WritingError.unfinished) {
            try await WriteBookUseCase(assistant: assistant).add([stories[0]], to: SampleStories.book)
        }
        #expect(assistant.tasks.count == 1)
    }

    @Test func workThatStaysUnfinishedIsHandedBackAsUnfinished() async throws {
        let assistant = PlayedWritingAssistant { _, onTool in
            _ = try onTool("add_act", ToolArguments(["title": "More"]))
            throw WritingError.unfinished
        }

        let draft = try await WriteBookUseCase(assistant: assistant).add([stories[0]], to: SampleStories.book)

        #expect(draft.unfinished == .init(reason: .unfinished, recordings: ["r-boat"]))
        #expect(!draft.book.recordingIDs.contains("r-boat"))
        #expect(assistant.tasks.count == 4)
    }

    @Test func aRetellingNamesThePassagesItDidNotReach() async throws {
        let assistant = PlayedWritingAssistant { task, onTool in
            guard task.prompt.contains("p-stairs, p-fog") else { throw WritingError.offline }
            _ = try onTool("edit_passage", ToolArguments(["id": "p-stairs", "text": "Steps. Counted aloud."]))
            throw WritingError.unfinished
        }
        let write = WriteBookUseCase(assistant: assistant)

        let draft = try await write.retell("a-light", of: SampleStories.book, in: .direct, recordings: stories)

        #expect(draft.unfinished == .init(reason: .offline, passages: ["p-fog"]))
        #expect(draft.changes.map(\.id) == ["p-stairs"])
    }

    @Test func theNextTaskReadsAPassageAgainBeforeItEdits() async throws {
        var rounds = 0
        let assistant = PlayedWritingAssistant { _, onTool in
            rounds += 1
            if rounds == 1 {
                _ = try onTool("read_passages", ToolArguments(["ids": "p-stairs"]))
                _ = try onTool("add_act", ToolArguments(["title": "More"]))
                throw WritingError.unfinished
            }
            #expect(throws: WritingError.badArguments("Read passage p-stairs with read_passages before you edit it.")) {
                try onTool("edit_passage", ToolArguments(["id": "p-stairs", "text": "Short."]))
            }
            return "Done"
        }

        _ = try await WriteBookUseCase(assistant: assistant).add([stories[0]], to: SampleStories.book)

        #expect(rounds == 2)
    }

    @Test func aRetellingWhoseLastAnswerFailsIsFinished() async throws {
        let assistant = PlayedWritingAssistant { _, onTool in
            for id in ["p-stairs", "p-fog"] {
                _ = try onTool("edit_passage", ToolArguments(["id": id, "text": "Retold."]))
            }
            throw WritingError.offline
        }

        let draft = try await WriteBookUseCase(assistant: assistant)
            .retell("a-light", of: SampleStories.book, in: .direct, recordings: stories)

        #expect(draft.unfinished == nil)
        #expect(draft.changes.count == 2)
    }

    @Test func aRetellingThatLeavesPassagesOutGoesOnWithThem() async throws {
        let assistant = PlayedWritingAssistant { task, onTool in
            let id = task.prompt.contains("p-stairs, p-fog") ? "p-stairs" : "p-fog"
            _ = try onTool("edit_passage", ToolArguments(["id": id, "text": "Retold."]))
            return "Done"
        }

        let draft = try await WriteBookUseCase(assistant: assistant)
            .retell("a-light", of: SampleStories.book, in: .direct, recordings: stories)

        #expect(assistant.tasks.count == 2)
        #expect(draft.unfinished == nil)
        #expect(draft.changes.count == 2)
    }

    @Test func longWorkGetsMoreSteps() async throws {
        let assistant = PlayedWritingAssistant { _, _ in "Done" }
        var long = stories[0]
        long.duration = 3600
        let write = WriteBookUseCase(assistant: assistant)

        _ = try await write.add([stories[0], long], to: SampleStories.book)

        #expect(assistant.tasks.map(\.maxSteps) == [21, 60])
    }

    @Test func aRetellingReadsTheWordsOfEveryRecordingBehindAPassage() async throws {
        let assistant = PlayedWritingAssistant { _, _ in "Done" }
        var book = SampleStories.book
        book.acts[0].passages[1].sources.append(.init(recordingID: "r-boat", start: 0, end: 80))

        _ = try await WriteBookUseCase(assistant: assistant).retell("a-light", of: book, in: .warm, recordings: stories)

        let prompt = try #require(assistant.tasks.first?.prompt)
        #expect(prompt.contains("I rang the bell every two minutes until morning."))
        #expect(prompt.contains("The boat never had a name"))
        #expect(!prompt.contains("Keep every fact its present text has"))
    }

    @Test func aPassageWhoseRecordingIsGoneKeepsItsFacts() async throws {
        let assistant = PlayedWritingAssistant { _, _ in "Done" }

        _ = try await WriteBookUseCase(assistant: assistant).retell(
            "a-light", of: SampleStories.book, in: .warm, recordings: []
        )

        #expect(assistant.tasks.first?.prompt.contains("Keep every fact its present text has") == true)
    }
}
