import Foundation

/// The cloth a book is bound in.
public enum CoverStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case oxblood, marigold, moss, dusk, walnut

    public var id: Self { self }
}
