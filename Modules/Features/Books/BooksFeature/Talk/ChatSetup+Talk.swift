import Domain
import Foundation

extension ChatSetup {
    /// What the reader sees of the chat before they say anything, and while the AI works.
    @MainActor static func talk(about book: Book, with talk: BookTalk) -> ChatSetup {
        ChatSetup(
            id: book.id, system: talk.system, tools: talk.tools, title: book.title,
            intro: book.isEmpty ? String(localized: """
            There is nothing in this book yet. Tell me a story here, or add a recording from the book's menu.
            """) : String(localized: """
            Ask about your book, or say what should change. You see every change before the book takes it.
            """),
            placeholder: String(localized: "Ask your book"),
            suggestions: book.isEmpty ? [String(localized: "Help me begin my book")] : [
                String(localized: "Tell the whole book in shorter, simpler sentences"),
                String(localized: "What is missing from my story?"),
                String(localized: "From now on, leave out family names"),
            ],
            toolLabels: labels
        )
    }

    private static var labels: [String: String] {
        [
            "read_outline": String(localized: "Looking through the book"),
            "read_passages": String(localized: "Reading the pages"),
            "read_recording": String(localized: "Reading a recording"),
            "add_act": String(localized: "Opening a chapter"),
            "rename_act": String(localized: "Renaming a chapter"),
            "remove_act": String(localized: "Taking out a chapter"),
            "add_passage": String(localized: "Writing"),
            "edit_passage": String(localized: "Rewriting"),
            "remove_passage": String(localized: "Taking out a passage"),
            "retell": String(localized: "Retelling, which takes a few minutes"),
            "add_rule": String(localized: "Noting a rule"),
            "remove_rule": String(localized: "Ending a rule"),
        ]
    }
}
