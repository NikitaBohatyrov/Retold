import Domain
import Foundation

/// A `ChatSetup` in the shape the AI page reads.
nonisolated struct AIChatPayload: Encodable {
    let id: String
    let system: String
    let tools: [AITaskPayload.Tool]
    let title: String
    let intro: String
    let placeholder: String
    let suggestions: [String]
    let toolLabels: [String: String]

    init(_ setup: ChatSetup) {
        id = setup.id
        system = setup.system
        tools = AITaskPayload.tools(setup.tools)
        title = setup.title
        intro = setup.intro
        placeholder = setup.placeholder
        suggestions = setup.suggestions
        toolLabels = setup.toolLabels
    }

    func json() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}
