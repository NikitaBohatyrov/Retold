import Domain
import Foundation

#if DEBUG
/// Plays the AI from a script, and keeps the tasks it was given.
public final class PlayedWritingAssistant: WritingAssistant {
    public typealias Script = (WritingTask, ToolHandler) async throws -> String

    public private(set) var tasks: [WritingTask] = []
    private let script: Script

    public init(_ script: @escaping Script) {
        self.script = script
    }

    public func run(_ task: WritingTask, onTool: @escaping ToolHandler) async throws -> String {
        tasks.append(task)
        return try await script(task, onTool)
    }
}
#endif
