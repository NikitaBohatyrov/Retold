import Foundation

/// The arguments of one tool call, read leniently: models send numbers as text and text as numbers.
public struct ToolArguments: Sendable {
    private let values: [String: String]

    public init(_ values: [String: String]) {
        self.values = values
    }

    public init(json: String) throws {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        guard let object else { throw WritingError.badArguments("The arguments must be an object.") }
        values = object.compactMapValues { value in
            switch value {
            case let text as String: text
            case let number as NSNumber: number.stringValue
            default: nil
            }
        }
    }

    public func text(_ name: String) throws -> String {
        guard let value = optionalText(name) else {
            throw WritingError.badArguments("Missing argument: \(name).")
        }
        return value
    }

    public func optionalText(_ name: String) -> String? {
        guard let value = values[name]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}
