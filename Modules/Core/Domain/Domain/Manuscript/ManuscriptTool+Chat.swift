import Foundation

/// The tools of the chat. There the person can ask for anything, so the AI can also take things out, and a fact may
/// come from what they type.
extension ManuscriptTool {
    static let chat = [readOutline, readPassages, readRecording, addAct, renameAct, removeAct].map(\.definition)
        + [chatAddition, chatEdit, removePassage.definition, retelling, addRule.definition, removeRule.definition]

    /// Not a tool of the editor, since it is a piece of writing of its own (`BookTalk`).
    static let retellName = "retell"

    var chatDefinition: WritingTool {
        switch self {
        case .readOutline:
            tool("Reads the book's acts, the opening words of every passage, the person's rules and the recordings.")
        case .readRecording:
            tool("Reads all that was told in one recording.", [text("id", "The recording id")])
        case .renameAct:
            tool("Gives an act another title.", [text("act", "The act id"), text("title", "The new title")])
        case .removeAct:
            tool("Takes an act with all its passages out of the book.", [text("act", "The act id")])
        case .removePassage:
            tool("Takes a passage out of the book.", [text("id", "The passage id")])
        case .addRule:
            tool(
                "Keeps a lasting rule with the book. Every later writing and retelling follows it.",
                [text("rule", "The rule in one sentence, in the person's language")]
            )
        case .removeRule:
            tool("Ends a rule.", [
                .init(name: "number", kind: .integer, description: "Its number in read_outline"),
            ])
        case .readPassages, .addAct, .addPassage, .editPassage: definition
        }
    }

    private static let chatAddition = WritingTool(
        name: addPassage.rawValue,
        description: """
        Adds a passage to an act. Say where a recording tells it. Leave recording, from and to out only when the \
        person typed the facts in this chat.
        """,
        parameters: addPassage.definition.parameters.map(typedOrTold)
    )

    private static let chatEdit = WritingTool(
        name: editPassage.rawValue,
        description: """
        Replaces the text of a passage you have read. Say where a recording tells what you add. Leave recording, from \
        and to out when you add nothing, or when the person typed it in this chat.
        """,
        parameters: editPassage.definition.parameters.map(typedOrTold)
    )

    private static let retelling = WritingTool(
        name: retellName,
        description: """
        Rewrites every passage of an act, or of the whole book, in another style, from the words that were told. Use \
        it for anything larger than two or three passages. It takes minutes, so call it once and wait.
        """,
        parameters: [
            .init(name: "style", kind: .string, description: "How to tell it, in one to three sentences"),
            .init(
                name: "act", kind: .string, description: "The act id. Leave out for the whole book.", isRequired: false
            ),
        ]
    )

    private static func typedOrTold(_ parameter: WritingTool.Parameter) -> WritingTool.Parameter {
        guard telling.contains(parameter) else { return parameter }
        var optional = parameter
        optional.isRequired = false
        return optional
    }

    private func tool(_ description: String, _ parameters: [WritingTool.Parameter] = []) -> WritingTool {
        WritingTool(name: rawValue, description: description, parameters: parameters)
    }

    private func text(_ name: String, _ description: String) -> WritingTool.Parameter {
        .init(name: name, kind: .string, description: description)
    }
}
