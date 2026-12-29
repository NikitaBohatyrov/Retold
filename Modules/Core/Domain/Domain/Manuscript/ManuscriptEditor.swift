import Foundation

/// The AI's hands on a book. It runs each tool call on a draft, refuses the ones that would lose or invent something,
/// and lists what changed. The book itself changes only when the reader accepts the draft.
struct ManuscriptEditor {
    var draft: Book
    let original: Book
    let recordings: [Recording.ID: Recording]
    /// The passages the AI has read in full. It may edit only these, never one it knows from the outline alone.
    var readable: Set<Passage.ID>
    /// Whether the person is in the conversation, as in the chat. What they type counts as told, and they may take
    /// things out.
    private let isChat: Bool
    /// The passages it has rewritten.
    private(set) var edited: Set<Passage.ID> = []

    init(book: Book, recordings: [Recording], readable: Set<Passage.ID> = [], isChat: Bool = false) {
        draft = book
        original = book
        self.recordings = Dictionary(recordings.map { ($0.id, $0) }) { first, _ in first }
        self.readable = readable
        self.isChat = isChat
    }

    var changes: [BookChange] { draft.changes(since: original) }

    mutating func perform(_ tool: String, _ arguments: ToolArguments) throws -> String {
        switch ManuscriptTool(rawValue: tool) {
        case .readPassages: return try readPassages(arguments)
        case .addAct: return try addAct(arguments)
        case .addPassage: return try addPassage(arguments)
        case .editPassage: return try editPassage(arguments)
        case .some(let tool) where isChat: return try performInChat(tool, arguments)
        default: throw WritingError.badArguments("There is no tool named \(tool).")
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
        let act = Act(title: try prose("title", arguments))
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
        // In the chat, a passage told from a recording can hold something the person typed as well.
        let passage = Passage(
            source: try told(arguments), when: try when(arguments), text: try prose("text", arguments),
            isFromChat: isChat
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
        changed.text = try prose("text", arguments)
        changed.when = try when(arguments) ?? changed.when
        // The person asked for this text, so a later retelling must not bring back what the recordings said.
        if isChat { changed.isFromChat = true }
        // The recording a new fact comes from joins the ones before it. A later retelling reads the words of them all.
        if arguments.optionalText("recording") != nil, let source = try told(arguments) {
            if !changed.sources.contains(source) { changed.sources.append(source) }
        }
        draft.acts[act].passages[passage] = changed
        edited.insert(id)
        return "Edited passage \(id)."
    }

    /// Words for the page. The AI reads passages with their metadata line and may repeat it, and what it repeats would
    /// be printed.
    func prose(_ name: String, _ arguments: ToolArguments) throws -> String {
        let text = try arguments.text(name).replacing(/<!--.*?-->/.dotMatchesNewlines(), with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw WritingError.badArguments("\(name) holds only metadata. Write the words the book prints.")
        }
        return text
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

    /// Where a fact was told. Only in the chat may it have been typed instead, which is nil.
    private func told(_ arguments: ToolArguments) throws -> Passage.Source? {
        if isChat, arguments.optionalText("recording") == nil { return nil }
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
