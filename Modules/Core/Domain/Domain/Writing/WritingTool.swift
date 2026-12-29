import Foundation

/// A tool the AI may call. Every argument is a string or an integer, which every provider reads the same way.
public struct WritingTool: Sendable, Equatable {
    public struct Parameter: Sendable, Equatable {
        public enum Kind: String, Sendable { case string, integer }

        public let name: String
        public let kind: Kind
        public let description: String
        public var isRequired: Bool

        public init(name: String, kind: Kind, description: String, isRequired: Bool = true) {
            self.name = name
            self.kind = kind
            self.description = description
            self.isRequired = isRequired
        }
    }

    public let name: String
    public let description: String
    public let parameters: [Parameter]

    public init(name: String, description: String, parameters: [Parameter]) {
        self.name = name
        self.description = description
        self.parameters = parameters
    }
}
