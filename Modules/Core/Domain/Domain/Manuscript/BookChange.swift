import Foundation

/// One change the AI proposes, shown to the reader before the book takes it.
public enum BookChange: Identifiable, Hashable, Sendable {
    case newAct(id: Act.ID, title: String)
    case added(Passage, actTitle: String)
    case edited(before: Passage, after: Passage, actTitle: String)

    public var id: String {
        switch self {
        case .newAct(let id, _): id
        case .added(let passage, _): passage.id
        case .edited(_, let after, _): after.id
        }
    }
}

public extension Book {
    /// What this version of the book changes in an older one, in book order.
    func changes(since old: Book) -> [BookChange] {
        ManuscriptEditor(comparing: old, with: self).changes
    }
}

public extension BookChange {
    /// The passage that is new or different, or nil for a new act.
    var passageID: Passage.ID? {
        switch self {
        case .newAct: nil
        case .added(let passage, _): passage.id
        case .edited(_, let after, _): after.id
        }
    }
}
