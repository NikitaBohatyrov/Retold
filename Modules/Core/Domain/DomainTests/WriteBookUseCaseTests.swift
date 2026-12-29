import PreviewSupport
import Testing
@testable import Domain

@MainActor
struct WriteBookUseCaseTests {
    @Test func eachRecordingMeetsTheBookTheLastOneLeft() async throws {
        let assistant = PlayedWritingAssistant { task, onTool in
            if task.prompt.contains("The book is empty") {
                _ = try onTool("add_act", ToolArguments(["title": "Beginnings"]))
            }
            return "Done"
        }

        let draft = try await WriteBookUseCase(assistant: assistant).add(
            Array(SampleStories.recordings.prefix(2)), to: Book(title: "New")
        )

        #expect(assistant.tasks.count == 2)
        #expect(assistant.tasks[1].prompt.contains("Beginnings"))
        #expect(draft.book.acts.count == 1)
        #expect(draft.book.recordingIDs == ["r-boat", "r-bakery"])
    }

    @Test func aRetellingStartsFromTheToldWordsAndLeavesOtherActsAlone() async throws {
        let assistant = PlayedWritingAssistant { _, onTool in
            _ = try onTool("edit_passage", ToolArguments(["id": "p-fog", "text": "Fog. A bell. Nine years old."]))
            #expect(throws: WritingError.self) {
                try onTool("edit_passage", ToolArguments(["id": "p-bakery", "text": "x"]))
            }
            return "Done"
        }

        let draft = try await WriteBookUseCase(assistant: assistant).retell(
            "a-light", of: SampleStories.book, in: .dramatic, recordings: SampleStories.recordings
        )

        let prompt = try #require(assistant.tasks.first?.prompt)
        #expect(prompt.contains("I rang the bell every two minutes until morning."))
        #expect(assistant.tasks.first?.system.contains(Tone.dramatic.guidance) == true)
        #expect(draft.changes.map(\.id) == ["p-fog"])
    }
}
