import Foundation
import PreviewSupport
import Testing
@testable import Domain

struct ManuscriptEditorTests {
    private let recording = Recording(id: "r-new", duration: 600)

    @Test func aNewStoryGoesWhereTheAIPutsIt() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording])

        _ = try editor.perform("add_passage", ToolArguments([
            "act": "a-one", "after": "p-one", "recording": "r-new", "from": "01:00", "to": "02:30",
            "when": "2004", "text": "The next winter was colder.",
        ]))

        let added = editor.draft.acts[0].passages[1]
        #expect(added.text == "The next winter was colder.")
        #expect(added.source == Passage.Source(recordingID: "r-new", start: 60, end: 150))
        #expect(editor.changes == [.added(added, actTitle: "The workshop")])
    }

    @Test func aPassageCannotBeEditedUnread() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording])
        let edit = ToolArguments(["id": "p-two", "text": "New words."])

        #expect(throws: WritingError.self) { try editor.perform("edit_passage", edit) }
        _ = try editor.perform("read_passages", ToolArguments(["ids": "p-two"]))
        _ = try editor.perform("edit_passage", edit)

        #expect(editor.draft.acts[0].passages[1].text == "New words.")
        #expect(editor.changes.count == 1)
    }

    @Test func metadataTheAIRepeatsNeverReachesThePage() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording], readable: ["p-one"])
        let line = "<!-- p:p-one rec:r-new t:01:00-02:30 -->"

        _ = try editor.perform("edit_passage", ToolArguments(["id": "p-one", "text": "\(line)\nIt smelled of pine."]))
        _ = try editor.perform("add_act", ToolArguments(["title": "<!-- act:a-new --> The sea"]))

        #expect(editor.draft.passages[0].text == "It smelled of pine.")
        #expect(editor.draft.acts.last?.title == "The sea")
        #expect(throws: WritingError.self) {
            try editor.perform("add_passage", ToolArguments([
                "act": "a-one", "recording": "r-new", "from": "01:00", "to": "02:30", "text": line,
            ]))
        }
    }

    @Test func readingAPassageDoesNotOpenItsNeighbours() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording])
        _ = try editor.perform("read_passages", ToolArguments(["ids": "p-two"]))

        #expect(throws: WritingError.self) {
            try editor.perform("edit_passage", ToolArguments(["id": "p-one", "text": "x"]))
        }
    }

    @Test(arguments: [("11:00", "12:00"), ("02:00", "01:00"), ("soon", "later")])
    func timesOutsideTheRecordingAreRefused(from: String, to: String) {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording])

        #expect(throws: WritingError.self) {
            try editor.perform("add_passage", ToolArguments([
                "act": "a-one", "recording": "r-new", "from": from, "to": to, "text": "x",
            ]))
        }
        #expect(editor.changes.isEmpty)
    }

    @Test func whatASecondRecordingAddsIsLinkedToIt() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording], readable: ["p-one"])
        let first = try #require(Book.fixture.passages.first?.source)

        _ = try editor.perform("edit_passage", ToolArguments([
            "id": "p-one", "text": "It smelled of pine and of rain.",
            "recording": "r-new", "from": "01:00", "to": "02:00",
        ]))

        let sources = editor.draft.acts[0].passages[0].sources
        #expect(sources == [first, .init(recordingID: "r-new", start: 60, end: 120)])
    }

    @Test(arguments: ["summer of 1987", "1987-13", "2003-07-14", "long ago"])
    func aDateTheManuscriptCannotKeepIsRefused(when: String) {
        var editor = ManuscriptEditor(book: .fixture, recordings: [recording], readable: ["p-two"])

        #expect(throws: WritingError.self) {
            try editor.perform("edit_passage", ToolArguments(["id": "p-two", "text": "x", "when": when]))
        }
        #expect(editor.changes.isEmpty)
    }

    @Test func anActOpensAfterAnother() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [])

        _ = try editor.perform("add_act", ToolArguments(["title": "School", "after": "a-one"]))

        #expect(editor.draft.acts.map(\.title) == ["The workshop", "School", "The sea"])
    }
}
