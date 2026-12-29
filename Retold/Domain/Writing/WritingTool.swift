import Foundation

/// A tool the AI may call. Every argument is a string or an integer, which every provider reads the same way.
nonisolated struct WritingTool: Sendable, Equatable {
    struct Parameter: Sendable, Equatable {
        enum Kind: String, Sendable { case string, integer }

        let name: String
        let kind: Kind
        let description: String
        var isRequired = true
    }

    let name: String
    let description: String
    let parameters: [Parameter]
}
