import Foundation

/// The cloth a book is bound in.
nonisolated enum CoverStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case terracotta, forest, midnight, plum, sand

    var id: Self { self }
}
