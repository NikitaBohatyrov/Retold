import Foundation
import PreviewSupport
import Testing
@testable import Domain

/// What the AI can do in the chat about a book, and what it cannot.
@MainActor
struct BookTalkTests {
    private let idle = PlayedWritingAssistant { _, _ in "Done" }

    @Test func nothingReachesTheBookBeforeTheDraftIsKept() async throws {
        let talk = makeTalk()

        _ = try await talk.perform("remove_act", ToolArguments(["act": "a-bread"]))

        #expect(talk.draft.acts.map(\.id) == ["a-light"])
        #expect(talk.book == SampleStories.book)
        #expect(talk.hasChanges)
        talk.keep(talk.draft)
        #expect(talk.book.acts.map(\.id) == ["a-light"])
        #expect(!talk.hasChanges)
    }

    @Test func noToolCanSaveDeleteABookOrTouchARecording() {
        #expect(Set(makeTalk().tools.map(\.name)) == [
            "read_outline", "read_passages", "read_recording", "add_act", "rename_act", "remove_act", "add_passage",
            "edit_passage", "remove_passage", "retell", "add_rule", "remove_rule",
        ])
    }

    @Test func theToolsOfTheChatAreNotThereWhileARecordingIsWorkedIn() {
        var editor = ManuscriptEditor(book: SampleStories.book, recordings: [])

        #expect(throws: WritingError.badArguments("There is no tool named remove_act.")) {
            try editor.perform("remove_act", ToolArguments(["act": "a-bread"]))
        }
    }

    @Test func aFactThePersonTypedNeedsNoRecording() async throws {
        let talk = makeTalk()

        _ = try await talk.perform("add_passage", ToolArguments(["act": "a-bread", "text": "The shop closed in 1987."]))

        let passage = try #require(talk.draft.acts[1].passages.last)
        #expect(passage.isFromChat)
        #expect(passage.sources.isEmpty)
    }

    @Test func aFactFromARecordingSaysWhere() async throws {
        let talk = makeTalk()

        _ = try await talk.perform("add_passage", ToolArguments([
            "act": "a-bread", "text": "Everybody was afraid of her.", "recording": "r-bakery", "from": "00:10",
            "to": "01:00",
        ]))

        let passage = try #require(talk.draft.acts[1].passages.last)
        // It may hold something the person typed too, which a retelling must not lose.
        #expect(passage.isFromChat)
        #expect(passage.source == .init(recordingID: "r-bakery", start: 10, end: 60))
    }

    @Test func onlyTheRecordingsOfTheBookCanBeRead() async throws {
        let talk = makeTalk()

        #expect(try await talk.perform("read_recording", ToolArguments(["id": "r-bakery"])).contains("Mrs. Halloran"))
        await #expect(throws: WritingError.self) {
            try await talk.perform("read_recording", ToolArguments(["id": "r-boat"]))
        }
    }

    @Test func aRecordingWorkedInHalfwayCanBeReadToo() async throws {
        var book = SampleStories.book
        book.acts[0].passages[0].sources = [.init(recordingID: "r-boat", start: 0, end: 60)]
        let talk = BookTalk(
            book: book, recordings: SampleStories.recordings, write: WriteBookUseCase(assistant: idle)
        )

        #expect(try await talk.perform("read_recording", ToolArguments(["id": "r-boat"])).contains("boat"))
        #expect(try await talk.perform("read_outline", ToolArguments([:])).contains("r-boat"))
    }

    @Test func aRetellingKeepsWhatThePersonChangedInTheChat() async throws {
        let talk = makeTalk()
        _ = try await talk.perform("read_passages", ToolArguments(["ids": "p-stairs"]))
        _ = try await talk.perform("edit_passage", ToolArguments(["id": "p-stairs", "text": "A hundred steps."]))

        _ = try await talk.perform("retell", ToolArguments(["style": "Short sentences.", "act": "a-light"]))

        let task = try #require(idle.tasks.first)
        #expect(task.system.contains("Short sentences."))
        #expect(task.prompt.contains("bring back nothing it leaves out"))
    }

    @Test func theWholeBookIsRetoldActByAct() async throws {
        let assistant = Self.rewriting()
        let talk = makeTalk(assistant)

        _ = try await talk.perform("retell", ToolArguments(["style": "Simply."]))

        #expect(assistant.tasks.count == 2)
        #expect(talk.changes.compactMap(\.passageID) == ["p-stairs", "p-fog", "p-bakery", "p-loaf"])
    }

    @Test func aRetellingThatStopsTellsTheAIWhatIsLeftAndKeepsTheRest() async throws {
        let talk = makeTalk(PlayedWritingAssistant { task, onTool in
            guard task.prompt.contains("p-stairs, p-fog") else { throw WritingError.outOfCredit }
            return try Self.rewrite(["p-stairs", "p-fog"], onTool)
        })

        await #expect {
            try await talk.perform("retell", ToolArguments(["style": "Simply."]))
        } throws: { error in
            guard case .badArguments(let reason) = error as? WritingError else { return false }
            return reason.contains("a-bread") && !reason.contains("a-light")
        }
        #expect(talk.changes.count == 2)
    }

    @Test(.timeLimit(.minutes(1))) func workOnADiscardedDraftDoesNotComeBack() async throws {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (discarded, discard) = AsyncStream.makeStream(of: Void.self)
        let talk = makeTalk(PlayedWritingAssistant { _, onTool in
            start.yield()
            for await _ in discarded { break }
            return try Self.rewrite(["p-stairs", "p-fog"], onTool)
        })
        let retelling = Task {
            try await talk.perform("retell", ToolArguments(["style": "Simply.", "act": "a-light"]))
        }
        for await _ in started { break }

        talk.discard()
        discard.yield()

        await #expect {
            try await retelling.value
        } throws: { error in
            guard case .badArguments(let reason) = error as? WritingError else { return false }
            return reason.contains("discarded")
        }
        #expect(talk.draft == SampleStories.book)
    }

    @Test(.timeLimit(.minutes(1))) func aRuleEndedDuringARetellingStaysEnded() async throws {
        var book = SampleStories.book
        book.rules = ["No names."]
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (released, release) = AsyncStream.makeStream(of: Void.self)
        let assistant = PlayedWritingAssistant { _, onTool in
            start.yield()
            for await _ in released { break }
            return try Self.rewrite(["p-stairs", "p-fog"], onTool)
        }
        let talk = BookTalk(
            book: book, recordings: SampleStories.recordings, write: WriteBookUseCase(assistant: assistant)
        )
        async let retelling = talk.perform("retell", ToolArguments(["style": "Simply.", "act": "a-light"]))
        for await _ in started { break }

        talk.removeRule("No names.")
        release.yield()
        _ = try await retelling

        #expect(talk.draft.rules.isEmpty)
        #expect(talk.changes.count == 2)
    }

    @Test(.timeLimit(.minutes(1))) func discardingStopsTheToolsThatWaitToo() async throws {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (released, release) = AsyncStream.makeStream(of: Void.self)
        let talk = makeTalk(PlayedWritingAssistant { _, onTool in
            start.yield()
            for await _ in released { break }
            return try Self.rewrite(["p-stairs", "p-fog"], onTool)
        })
        let retelling = Task { try await talk.perform("retell", ToolArguments(["style": "Simply."])) }
        for await _ in started { break }
        let removal = Task { try await talk.perform("remove_passage", ToolArguments(["id": "p-loaf"])) }
        while talk.waiting < 2 { await Task.yield() }

        talk.discard()
        release.yield()

        await #expect(throws: WritingError.self) { try await retelling.value }
        await #expect(throws: WritingError.self) { try await removal.value }
        #expect(talk.draft == SampleStories.book)
    }

    @Test(.timeLimit(.minutes(1))) func aToolWaitsForTheOneBeforeIt() async throws {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (released, release) = AsyncStream.makeStream(of: Void.self)
        let talk = makeTalk(PlayedWritingAssistant { _, onTool in
            start.yield()
            for await _ in released { break }
            return try Self.rewrite(["p-stairs", "p-fog"], onTool)
        })
        async let retelling = talk.perform("retell", ToolArguments(["style": "Simply.", "act": "a-light"]))
        for await _ in started { break }
        async let removal = talk.perform("remove_passage", ToolArguments(["id": "p-stairs"]))
        await Task.yield()

        release.yield()
        _ = try await (retelling, removal)

        #expect(talk.draft.acts[0].passages.map(\.text) == ["Retold."])
    }

    @Test func aRuleStaysWithTheBookAndReachesEveryLaterWriting() async throws {
        let rule = "Never use my brother's real name."
        let talk = makeTalk()
        _ = try await talk.perform("add_rule", ToolArguments(["rule": rule]))
        #expect(talk.changes == [.newRule(rule)])

        let book = try ManuscriptCodec.book(from: ManuscriptCodec.markdown(talk.draft))
        #expect(book.rules == [rule])
        let write = WriteBookUseCase(assistant: idle)
        _ = try await write.add([SampleStories.recordings[0]], to: book)
        _ = try await write.retell("a-light", of: book, in: .direct, recordings: SampleStories.recordings)

        #expect(idle.tasks.count == 2)
        #expect(idle.tasks.allSatisfy { $0.system.contains(rule) })
    }

    @Test func aRuleTheReaderEndsLeavesTheRestOfTheDraft() async throws {
        var book = SampleStories.book
        book.rules = ["No names."]
        let talk = BookTalk(book: book, recordings: [], write: WriteBookUseCase(assistant: idle))
        _ = try await talk.perform("rename_act", ToolArguments(["act": "a-light", "title": "The light"]))

        talk.removeRule("No names.")

        #expect(talk.book.rules.isEmpty)
        #expect(talk.changes == [.renamedAct(id: "a-light", before: "A hundred and twelve steps", after: "The light")])
    }

    @Test func aConversationBelongsToOneBookWhateverIsInIt() async throws {
        let talk = makeTalk()
        let before = talk.system
        _ = try await talk.perform("add_rule", ToolArguments(["rule": "No names."]))
        talk.keep(talk.draft)
        let other = BookTalk(book: .fixture, recordings: [], write: WriteBookUseCase(assistant: idle))

        #expect(talk.system == before)
        #expect(other.system != before)
    }

    @Test func whatIsGoneIsAChangeToo() async throws {
        let talk = makeTalk()

        _ = try await talk.perform("remove_passage", ToolArguments(["id": "p-loaf"]))
        _ = try await talk.perform("remove_act", ToolArguments(["act": "a-light"]))

        #expect(talk.changes.map(\.id) == ["a-light", "p-stairs", "p-fog", "p-loaf"])
        #expect(talk.changes.compactMap(\.formerPassageID) == ["p-stairs", "p-fog", "p-loaf"])
        #expect(talk.changes.compactMap(\.passageID).isEmpty)
    }

    private func makeTalk(_ assistant: PlayedWritingAssistant? = nil) -> BookTalk {
        BookTalk(
            book: SampleStories.book, recordings: SampleStories.recordings,
            write: WriteBookUseCase(assistant: assistant ?? idle)
        )
    }

    /// Rewrites every passage it is asked to.
    private static func rewriting() -> PlayedWritingAssistant {
        PlayedWritingAssistant { task, onTool in
            let isFirst = task.prompt.contains("p-stairs, p-fog")
            return try rewrite(isFirst ? ["p-stairs", "p-fog"] : ["p-bakery", "p-loaf"], onTool)
        }
    }

    private static func rewrite(_ ids: [String], _ onTool: WritingAssistant.ToolHandler) throws -> String {
        for id in ids { _ = try onTool("edit_passage", ToolArguments(["id": id, "text": "Retold."])) }
        return "Done"
    }
}
