import Foundation

/// One piece of work for the AI: what it should know, what it is asked, and which of the book's tools it may use.
nonisolated struct WritingTask: Sendable {
    let id: UUID
    var system: String
    var prompt: String
    var tools: [WritingTool]
    var maxSteps: Int
    var maxToolCalls: Int

    init(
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
