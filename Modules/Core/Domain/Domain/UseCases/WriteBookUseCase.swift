import Foundation

/// Works recordings into a book, or retells an act in another tone. It returns a draft for the reader to accept.
///
/// Work that stops early gives the draft as far as it came, with what is left. It throws only when there is nothing to
/// keep.
@MainActor
public struct WriteBookUseCase {
    /// How often the AI is sent back to work it could not finish in one go. After that the reader is asked.
    private static let rounds = 4

    let assistant: any WritingAssistant

    public init(assistant: any WritingAssistant) {
        self.assistant = assistant
    }

    /// The AI reads the outline and the new material, and decides whether each story continues an act, changes a
    /// passage or opens a new act. It works in one recording at a time, in the order given, so each one meets the book
    /// the last one left.
    ///
    /// `onDraft` gets the draft after each change, so the reader can watch the book being written.
    public func add(
        _ recordings: [Recording], to book: Book, onProgress: (Recording) -> Void = { _ in },
        onDraft: @escaping (Book) -> Void = { _ in }
    ) async throws -> Draft {
        var draft = book
        for (index, recording) in recordings.enumerated() {
            onProgress(recording)
            var editor = ManuscriptEditor(book: draft, recordings: [recording])
            do {
                try await finish(&editor, onDraft: onDraft) { WritingPrompt.adding(recording, to: $0.draft) }
            } catch {
                guard editor.draft != book else { throw error }
                let rest = Unfinished(reason: WritingError(error), recordings: recordings[index...].map(\.id))
                return Draft(editor.draft, from: book, unfinished: rest)
            }
            draft = editor.draft
            if !draft.recordingIDs.contains(recording.id) { draft.recordingIDs.append(recording.id) }
        }
        return Draft(draft, from: book)
    }

    /// Each passage is rewritten from the words that were told, so a tone can change many times and drift from
    /// nothing. `passages` picks some of the act's passages, to go on with the rest of an act.
    public func retell(
        _ actID: Act.ID, of book: Book, in tone: Tone, passages: Set<Passage.ID>? = nil, recordings: [Recording],
        onDraft: @escaping (Book) -> Void = { _ in }
    ) async throws -> Draft {
        let told = Set(book.acts.first { $0.id == actID }?.passages.map(\.id) ?? [])
        let ids = passages.map(told.intersection) ?? told
        guard !ids.isEmpty else { return Draft(book, from: book) }
        var editor = ManuscriptEditor(book: book, recordings: recordings, readable: ids)
        do {
            try await finish(&editor, onDraft: onDraft) { editor in
                let left = ids.subtracting(editor.edited)
                guard !left.isEmpty else { return nil }
                return WritingPrompt.retelling(left, of: actID, in: editor.draft, tone: tone, recordings: recordings)
            }
        } catch {
            guard editor.draft != book else { throw error }
            let rest = Unfinished(reason: WritingError(error), passages: ids.subtracting(editor.edited))
            return Draft(editor.draft, from: book, unfinished: rest)
        }
        return Draft(editor.draft, from: book)
    }

    /// Runs a task until the AI says it is done. A long recording can take more steps than one task has, so the AI
    /// goes on in a new one that starts from the draft, for as long as each brings the book further.
    private func finish(
        _ editor: inout ManuscriptEditor, onDraft: @escaping (Book) -> Void,
        nextTask: (ManuscriptEditor) -> WritingTask?
    ) async throws {
        for round in 1...Self.rounds {
            guard let task = nextTask(editor) else { return }
            let before = editor.draft
            do {
                return try await run(task, with: &editor, onDraft: onDraft)
            } catch WritingError.unfinished where round < Self.rounds && editor.draft != before {
                continue
            }
        }
    }

    private func run(
        _ task: WritingTask, with editor: inout ManuscriptEditor, onDraft: @escaping (Book) -> Void
    ) async throws {
        var current = editor
        defer { editor = current }
        _ = try await assistant.run(task) { name, arguments in
            let before = current.draft
            let result = try current.perform(name, arguments)
            if current.draft != before { onDraft(current.draft) }
            return result
        }
    }
}
