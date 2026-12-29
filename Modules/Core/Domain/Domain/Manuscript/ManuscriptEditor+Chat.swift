import Foundation

/// What the AI may do only while the person is there to ask for it.
extension ManuscriptEditor {
    mutating func performInChat(_ tool: ManuscriptTool, _ arguments: ToolArguments) throws -> String {
        switch tool {
        case .readOutline: outline
        case .readRecording: try readRecording(arguments)
        case .renameAct: try renameAct(arguments)
        case .removeAct: try removeAct(arguments)
        case .removePassage: try removePassage(arguments)
        case .addRule: try addRule(arguments)
        case .removeRule: try removeRule(arguments)
        case .readPassages, .addAct, .addPassage, .editPassage: try perform(tool.rawValue, arguments)
        }
    }

    private var outline: String {
        let rules = draft.rules.enumerated().map { "\($0.offset + 1). \($0.element)" }
        let told = recordings.values.sorted { $0.createdAt < $1.createdAt }.map { recording in
            "\(recording.id): \(recording.digest?.title ?? "Untitled"), \(Timecode.text(recording.duration)) long"
        }
        return """
        # \(draft.title)
        \(BookContext(book: draft).outline)

        # The person's rules for this book
        \(rules.isEmpty ? "None." : rules.joined(separator: "\n"))

        # The recordings it was made from
        \(told.isEmpty ? "None." : told.joined(separator: "\n"))
        """
    }

    private func readRecording(_ arguments: ToolArguments) throws -> String {
        let id = try arguments.text("id")
        guard let recording = recordings[id] else {
            throw WritingError.badArguments("No recording of this book has the id \(id).")
        }
        return RecordingMaterial.markdown(recording)
    }

    private mutating func renameAct(_ arguments: ToolArguments) throws -> String {
        let index = try act(arguments)
        draft.acts[index].title = try prose("title", arguments)
        return "Renamed act \(draft.acts[index].id)."
    }

    private mutating func removeAct(_ arguments: ToolArguments) throws -> String {
        let act = draft.acts.remove(at: try act(arguments))
        act.passages.forEach { leaveOut($0) }
        return "Removed act \(act.id) and its \(act.passages.count) passages."
    }

    private mutating func removePassage(_ arguments: ToolArguments) throws -> String {
        let id = try arguments.text("id")
        guard let (act, passage) = draft.location(of: id) else {
            throw WritingError.badArguments("No passage has the id \(id).")
        }
        leaveOut(draft.acts[act].passages.remove(at: passage))
        return "Removed passage \(id)."
    }

    /// Remembers what was taken out of a recording that is only partly in the book. When the rest is added, it would
    /// look as if it had been forgotten.
    private mutating func leaveOut(_ passage: Passage) {
        draft.leftOut += passage.sources.filter { !draft.recordingIDs.contains($0.recordingID) }
    }

    private mutating func addRule(_ arguments: ToolArguments) throws -> String {
        // The manuscript keeps a rule on one line.
        let rule = try arguments.text("rule").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard rule.count <= Self.longestRule else {
            throw WritingError.badArguments("A rule has at most \(Self.longestRule) characters. Say it shorter.")
        }
        guard !draft.rules.contains(rule) else { return "That is a rule already." }
        guard draft.rules.count < Self.mostRules else {
            throw WritingError.badArguments("The book has its most rules, \(Self.mostRules). Remove one first.")
        }
        draft.rules.append(rule)
        return "Added rule \(draft.rules.count)."
    }

    private mutating func removeRule(_ arguments: ToolArguments) throws -> String {
        guard let number = Int(try arguments.text("number")), draft.rules.indices.contains(number - 1) else {
            throw WritingError.badArguments("There is no rule with that number. read_outline lists them.")
        }
        return "Removed the rule \"\(draft.rules.remove(at: number - 1))\"."
    }

    private func act(_ arguments: ToolArguments) throws -> Int {
        let id = try arguments.text("act")
        guard let index = draft.acts.firstIndex(where: { $0.id == id }) else {
            throw WritingError.badArguments("No act has the id \(id).")
        }
        return index
    }

    // Every rule goes along with every later piece of writing, which the person pays for.
    private static let longestRule = 300
    private static let mostRules = 30
}
