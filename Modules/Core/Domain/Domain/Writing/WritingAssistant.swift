import Foundation

/// The AI that writes with the reader. It answers one task at a time and calls `onTool` for each tool it uses.
@MainActor
public protocol WritingAssistant: AnyObject {
    typealias ToolHandler = (_ name: String, _ arguments: ToolArguments) throws -> String

    /// Answers when the AI says the work is done. It throws `WritingError.unfinished` or
    /// `.interrupted` when the AI had to stop before.
    func run(_ task: WritingTask, onTool: @escaping ToolHandler) async throws -> String
}
