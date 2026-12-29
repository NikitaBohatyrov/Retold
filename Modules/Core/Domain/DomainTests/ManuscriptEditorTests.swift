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

    @Test func anActOpensAfterAnother() throws {
        var editor = ManuscriptEditor(book: .fixture, recordings: [])

        _ = try editor.perform("add_act", ToolArguments(["title": "School", "after": "a-one"]))

        #expect(editor.draft.acts.map(\.title) == ["The workshop", "School", "The sea"])
    }
}
