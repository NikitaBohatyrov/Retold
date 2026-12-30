import Domain
import Foundation

/// A `WritingTask` in the shape the AI page reads, with each tool's parameters as JSON Schema.
nonisolated struct AITaskPayload: Encodable {
    struct Property: Encodable {
        let type: String
        let description: String
    }

    struct Schema: Encodable {
        let type = "object"
        let properties: [String: Property]
        let required: [String]
        let additionalProperties = false
    }

    struct Tool: Encodable {
        let name: String
        let description: String
        let inputSchema: Schema
    }

    let id: String
    let system: String
    let prompt: String
    let tools: [Tool]
    let maxSteps: Int
    let maxToolCalls: Int

    static func tools(_ tools: [WritingTool]) -> [Tool] {
        tools.map { tool in
            Tool(name: tool.name, description: tool.description, inputSchema: Schema(
                properties: Dictionary(uniqueKeysWithValues: tool.parameters.map {
                    ($0.name, Property(type: $0.kind.rawValue, description: $0.description))
                }),
                required: tool.parameters.filter(\.isRequired).map(\.name)
            ))
        }
    }

    init(_ task: WritingTask) {
        id = task.id.uuidString
        system = task.system
        prompt = task.prompt
        maxSteps = task.maxSteps
        maxToolCalls = task.maxToolCalls
        tools = Self.tools(task.tools)
    }

    func json() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}
