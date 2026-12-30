import Foundation

/// A conversation with the AI about one thing, and how it looks to the person before they say anything.
public struct ChatSetup: Sendable {
    /// Whatever the conversation is about. Two of these never share one.
    public let id: String
    public var system: String
    public var tools: [WritingTool]
    public var title: String
    public var intro: String
    public var placeholder: String
    public var suggestions: [String]
    /// What the person reads while a tool runs, by the tool's name.
    public var toolLabels: [String: String]

    public init(
        id: String, system: String, tools: [WritingTool], title: String = "", intro: String = "",
        placeholder: String = "", suggestions: [String] = [], toolLabels: [String: String] = [:]
    ) {
        self.id = id
        self.system = system
        self.tools = tools
        self.title = title
        self.intro = intro
        self.placeholder = placeholder
        self.suggestions = suggestions
        self.toolLabels = toolLabels
    }
}

/// Runs a tool the AI calls in a chat. Unlike a writing task's, it may take minutes and can be stopped.
public typealias ChatToolHandler = @MainActor (_ name: String, _ arguments: ToolArguments) async throws -> String
