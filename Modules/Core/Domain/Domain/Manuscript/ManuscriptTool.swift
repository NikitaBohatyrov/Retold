import Foundation

/// The tools the AI edits a book with.
enum ManuscriptTool: String, CaseIterable, Sendable {
    case readPassages = "read_passages"
    case addAct = "add_act"
    case addPassage = "add_passage"
    case editPassage = "edit_passage"

    var definition: WritingTool {
        switch self {
        case .readPassages:
            WritingTool(
                name: rawValue,
                description: "Reads passages in full, each with the passage before and after it as context.",
                parameters: [.init(name: "ids", kind: .string, description: "Passage ids, separated by commas")]
            )
        case .addAct:
            WritingTool(name: rawValue, description: "Adds an act (a chapter) and returns its id.", parameters: [
                .init(name: "title", kind: .string, description: "A short, evocative chapter title"),
                .init(
                    name: "after", kind: .string,
                    description: "The act id it follows, or start. Leave out for the end.", isRequired: false
                ),
            ])
        case .addPassage:
            WritingTool(name: rawValue, description: "Adds a passage told in a recording to an act.", parameters: [
                .init(name: "act", kind: .string, description: "The act id"),
                .init(
                    name: "after", kind: .string,
                    description: "The passage id it follows, or start. Leave out for the end.", isRequired: false
                ),
            ] + Self.telling + [
                Self.when,
                .init(name: "text", kind: .string, description: "The passage as the book prints it"),
            ])
        case .editPassage:
            WritingTool(
                name: rawValue, description: "Adds what a recording tells to a passage you have read.",
                parameters: Self.edit + Self.telling
            )
        }
    }

    /// `edit_passage` for work that rewrites what is already told and adds nothing to it.
    static let retellPassage = WritingTool(
        name: ManuscriptTool.editPassage.rawValue, description: "Replaces the text of a passage you have read.",
        parameters: edit
    )

    private static let edit: [WritingTool.Parameter] = [
        .init(name: "id", kind: .string, description: "The passage id"),
        .init(name: "text", kind: .string, description: "The whole new text"),
        when,
    ]

    /// Where in the recordings the facts are, which every new fact in the book has to say.
    private static let telling: [WritingTool.Parameter] = [
        .init(name: "recording", kind: .string, description: "The recording id the story comes from"),
        .init(name: "from", kind: .string, description: "When the story starts in the recording, such as 04:12"),
        .init(name: "to", kind: .string, description: "When it ends in the recording, such as 05:30"),
    ]

    private static let when = WritingTool.Parameter(
        name: "when", kind: .string,
        description: "When it happened, only if told: 2003, 2003-07 or 2003-summer", isRequired: false
    )
}
