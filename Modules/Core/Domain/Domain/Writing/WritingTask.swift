import Foundation

/// One piece of work for the AI: what it should know, what it is asked, and which of the book's tools it may use.
public struct WritingTask: Sendable {
    public let id: UUID
    public var system: String
    public var prompt: String
    public var tools: [WritingTool]
    public var maxSteps: Int
    public var maxToolCalls: Int

    public init(
        id: UUID = UUID(), system: String, prompt: String, tools: [WritingTool] = [],
        maxSteps: Int = 12, maxToolCalls: Int = 24
    ) {
        self.id = id
        self.system = system
        self.prompt = prompt
        self.tools = tools
        self.maxSteps = maxSteps
        self.maxToolCalls = maxToolCalls
    }
}
