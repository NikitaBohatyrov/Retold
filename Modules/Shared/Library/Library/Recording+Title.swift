import Domain
import Foundation

extension Recording {
    /// The summary's title, or the day it was told until there is one.
    public var displayTitle: String {
        if let title = digest?.title, !title.isEmpty { return title }
        return String(localized: "Story from \(createdAt.formatted(date: .abbreviated, time: .shortened))")
    }
}
