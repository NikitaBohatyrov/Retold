import Foundation
import Observation

/// A conversation about one book. The AI works on a draft, and the book itself changes only when the reader keeps it.
///
/// The AI has no tool that saves, deletes a book or touches a recording.
@MainActor
@Observable
public final class BookTalk {
    public private(set) var draft: Book
    /// The book as the reader last kept it.
    public private(set) var book: Book

    @ObservationIgnored private let recordings: [Recording]
    @ObservationIgnored private let write: WriteBookUseCase
    @ObservationIgnored private var editor: ManuscriptEditor
    /// The tool that runs, or ran last. The next one waits for it, because each has to meet the draft the last left.
    @ObservationIgnored private var last: Task<String, any Error>?
    @ObservationIgnored private var running: Set<Task<String, any Error>> = []
    /// Counts the drafts thrown away, so that work begun on one of them cannot write into the next.
    @ObservationIgnored private var discarded = 0

    /// `recordings` are all there are. The AI gets to read only those the book was made from.
    public init(book: Book, recordings: [Recording], write: WriteBookUseCase) {
        self.book = book
        draft = book
        let used = book.usedRecordingIDs
        self.recordings = recordings.filter { used.contains($0.id) }
        self.write = write
        editor = ManuscriptEditor(book: book, recordings: self.recordings, isChat: true)
    }

    public var changes: [BookChange] { draft.changes(since: book) }
    public var hasChanges: Bool { draft != book }
    /// How many tools run or wait their turn.
    var waiting: Int { running.count }

    /// Stays the same for as long as the book exists, because the conversation is kept under it. What changes, the AI
    /// reads with its tools.
    public var system: String { WritingPrompt.talking(about: book.id) }
    public var tools: [WritingTool] { ManuscriptTool.chat }

    public func perform(_ tool: String, _ arguments: ToolArguments) async throws -> String {
        let begun = discarded
        let task = Task { [previous = last] in
            _ = await previous?.result
            try Task.checkCancellation()
            return tool == ManuscriptTool.retellName ? try await retell(arguments) : try edit(tool, arguments)
        }
        last = task
        running.insert(task)
        defer { running.remove(task) }
        do {
            return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        } catch where discarded != begun {
            throw WritingError.badArguments(
                "The person discarded the changes. Stop here. Do not make them again unless they ask."
            )
        }
    }

    /// The draft is the book now. Call it once the draft is saved.
    public func keep(_ saved: Book) {
        book = saved
    }

    /// Goes back to the book as it was last kept, and stops whatever still works on the draft.
    public func discard() {
        running.forEach { $0.cancel() }
        discarded += 1
        // A new editor, because the AI has to read again what it knew from the version that is gone.
        editor = ManuscriptEditor(book: book, recordings: recordings, isChat: true)
        draft = book
    }

    /// Ends a rule at the reader's own wish, which needs no review. The rest of the draft stays a draft. Call it once
    /// the book is saved without the rule.
    public func removeRule(_ rule: String) {
        book.rules.removeAll { $0 == rule }
        editor.draft.rules.removeAll { $0 == rule }
        draft = editor.draft
    }

    private func edit(_ tool: String, _ arguments: ToolArguments) throws -> String {
        let result = try editor.perform(tool, arguments)
        if draft != editor.draft { draft = editor.draft }
        return result
    }

    private func retell(_ arguments: ToolArguments) async throws -> String {
        let style = try arguments.text("style")
        let acts = try acts(arguments)
        let begun = discarded
        for (index, act) in acts.enumerated() {
            editor.readable.subtract(act.passages.map(\.id))
            let result: WriteBookUseCase.Draft
            do {
                result = try await write.retell(
                    act.id, of: draft, style: style, recordings: recordings
                ) { [weak self] in
                    if self?.discarded == begun { self?.take($0) }
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw WritingError.badArguments(Self.report(WritingError(error), left: acts[index...]))
            }
            try Task.checkCancellation()
            take(result.book)
            if let unfinished = result.unfinished {
                throw WritingError.badArguments(Self.report(unfinished.reason, left: acts[index...]))
            }
        }
        return "Retold \(acts.map(\.id).joined(separator: ", ")). The person can look at it now."
    }

    /// Takes over what a retelling has written. It began with a copy of the draft and changes no rule, so a rule the
    /// reader has ended since then stays ended.
    private func take(_ retold: Book) {
        var book = retold
        book.rules = draft.rules
        editor.draft = book
        draft = book
    }

    private func acts(_ arguments: ToolArguments) throws -> [Act] {
        guard let id = arguments.optionalText("act") else { return draft.acts.filter { !$0.passages.isEmpty } }
        guard let act = draft.acts.first(where: { $0.id == id }) else {
            throw WritingError.badArguments("No act has the id \(id).")
        }
        return [act]
    }

    private static func report(_ reason: WritingError, left: ArraySlice<Act>) -> String {
        """
        The retelling stopped (\(reason)). What it finished is in the draft. Not done, or only in part: \
        \(left.map(\.id).joined(separator: ", ")). Tell the person, and go on with those only if they ask.
        """
    }
}
