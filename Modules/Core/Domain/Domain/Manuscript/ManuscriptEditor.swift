import Foundation

/// The AI's hands on a book. It runs each tool call on a draft, refuses the ones that would lose or invent something,
/// and lists what changed. The book itself changes only when the reader accepts the draft.
struct ManuscriptEditor {
    private(set) var draft: Book
    private let original: Book
    private let recordings: [Recording.ID: Recording]
    /// The passages the AI has read in full. It may edit only these, never one it knows from the outline alone.
    private var readable: Set<Passage.ID>
    /// The passages it has rewritten.
    private(set) var edited: Set<Passage.ID> = []

    init(book: Book, recordings: [Recording], readable: Set<Passage.ID> = []) {
        draft = book
        original = book
        self.recordings = Dictionary(recordings.map { ($0.id, $0) }) { first, _ in first }
        self.readable = readable
    }

    /// An editor whose changes are the difference between two versions of a book.
    init(comparing original: Book, with draft: Book) {
        self.init(book: original, recordings: [])
        self.draft = draft
    }

    mutating func perform(_ tool: String, _ arguments: ToolArguments) throws -> String {
        switch ManuscriptTool(rawValue: tool) {
        case .readPassages: try readPassages(arguments)
        case .addAct: try addAct(arguments)
        case .addPassage: try addPassage(arguments)
        case .editPassage: try editPassage(arguments)
        case nil: throw WritingError.badArguments("There is no tool named \(tool).")
        }
    }

    /// What the draft changes, in book order.
    var changes: [BookChange] {
        let before = Dictionary(original.passages.map { ($0.id, $0) }) { first, _ in first }
        let knownActs = Set(original.acts.map(\.id))
        return draft.acts.flatMap { act in
            let opening = knownActs.contains(act.id) ? [] : [BookChange.newAct(id: act.id, title: act.title)]
            return opening + act.passages.compactMap { passage in
                guard let old = before[passage.id] else { return .added(passage, actTitle: act.title) }
                return old == passage ? nil : .edited(before: old, after: passage, actTitle: act.title)
            }
        }
    }

    private mutating func readPassages(_ arguments: ToolArguments) throws -> String {
        let ids = Set(try arguments.text("ids").split { $0 == "," || $0.isWhitespace }.map(String.init))
        let unknown = ids.filter { draft.location(of: $0) == nil }
        guard unknown.isEmpty else {
            throw WritingError.badArguments("No passage has the id \(unknown.sorted().joined(separator: ", ")).")
        }
        readable.formUnion(ids)
        return BookContext(book: draft).excerpt(of: ids)
    }

    private mutating func addAct(_ arguments: ToolArguments) throws -> String {
        let act = Act(title: try arguments.text("title"))
        if let after = arguments.optionalText("after") {
            guard let index = after == "start" ? -1 : draft.acts.firstIndex(where: { $0.id == after }) else {
                throw WritingError.badArguments("No act has the id \(after).")
            }
            draft.acts.insert(act, at: index + 1)
        } else {
            draft.acts.append(act)
        }
        return "Added act \(act.id)."
    }

    private mutating func addPassage(_ arguments: ToolArguments) throws -> String {
        let actID = try arguments.text("act")
        guard let actIndex = draft.acts.firstIndex(where: { $0.id == actID }) else {
            throw WritingError.badArguments("No act has the id \(actID).")
        }
        let passage = Passage(
            source: try source(arguments), when: try when(arguments), text: try arguments.text("text")
        )
        var index = draft.acts[actIndex].passages.endIndex
        if let after = arguments.optionalText("after") {
            guard let found = after == "start" ? -1
                : draft.acts[actIndex].passages.firstIndex(where: { $0.id == after }) else {
                throw WritingError.badArguments("Act \(actID) has no passage \(after).")
            }
            index = found + 1
        }
        draft.acts[actIndex].passages.insert(passage, at: index)
        readable.insert(passage.id)
        return "Added passage \(passage.id)."
    }

    private mutating func editPassage(_ arguments: ToolArguments) throws -> String {
        let id = try arguments.text("id")
        guard let (act, passage) = draft.location(of: id) else {
            throw WritingError.badArguments("No passage has the id \(id).")
        }
        guard readable.contains(id) else {
            throw WritingError.badArguments("Read passage \(id) with read_passages before you edit it.")
        }
        var changed = draft.acts[act].passages[passage]
        changed.text = try arguments.text("text")
        changed.when = try when(arguments) ?? changed.when
        // The recording a new fact comes from joins the ones before it. A later retelling reads the words of them all.
        if arguments.optionalText("recording") != nil {
            let source = try source(arguments)
            if !changed.sources.contains(source) { changed.sources.append(source) }
        }
        draft.acts[act].passages[passage] = changed
        edited.insert(id)
        return "Edited passage \(id)."
    }

    /// The manuscript keeps a date as one word, so any other form would come back changed when the book is read again.
    private func when(_ arguments: ToolArguments) throws -> String? {
        guard let when = arguments.optionalText("when") else { return nil }
        guard when.wholeMatch(of: /\d{4}(-(0[1-9]|1[0-2]|spring|summer|autumn|winter))?/) != nil else {
            throw WritingError.badArguments(
                "when must look like 2003, 2003-07 or 2003-summer. Leave it out if the time was not told that exactly."
            )
        }
        return when
    }

    private func source(_ arguments: ToolArguments) throws -> Passage.Source {
        let id = try arguments.text("recording")
        guard let recording = recordings[id] else {
            throw WritingError.badArguments("No recording here has the id \(id).")
        }
        guard let start = Timecode.seconds(try arguments.text("from")),
              let end = Timecode.seconds(try arguments.text("to")), start < end, start < recording.duration else {
            throw WritingError.badArguments(
                "from and to must be times such as 04:12 inside the recording, which lasts "
                    + "\(Timecode.text(recording.duration))."
            )
        }
        return Passage.Source(recordingID: id, start: start, end: min(end, recording.duration.rounded(.up)))
    }
}
