import Foundation

/// One change the AI proposes, shown to the reader before the book takes it.
public enum BookChange: Identifiable, Hashable, Sendable {
    case newAct(id: Act.ID, title: String)
    case renamedAct(id: Act.ID, before: String, after: String)
    case removedAct(id: Act.ID, title: String)
    case added(Passage, actTitle: String)
    case edited(before: Passage, after: Passage, actTitle: String)
    case removed(Passage, actTitle: String)
    case newRule(String)
    case removedRule(String)

    public var id: String {
        switch self {
        case .newAct(let id, _), .renamedAct(let id, _, _), .removedAct(let id, _): id
        case .added(let passage, _), .removed(let passage, _): passage.id
        case .edited(_, let after, _): after.id
        case .newRule(let rule), .removedRule(let rule): rule
        }
    }
}

public extension Book {
    /// What this version of the book changes in an older one: first what it has, in book order, then what it lost.
    func changes(since old: Book) -> [BookChange] {
        let passagesBefore = Dictionary(old.passages.map { ($0.id, $0) }) { first, _ in first }
        let actsBefore = Dictionary(old.acts.map { ($0.id, $0.title) }) { first, _ in first }
        let present = acts.flatMap { act -> [BookChange] in
            let opening: [BookChange] = switch actsBefore[act.id] {
            case nil: [.newAct(id: act.id, title: act.title)]
            case act.title: []
            case .some(let title): [.renamedAct(id: act.id, before: title, after: act.title)]
            }
            return opening + act.passages.compactMap { passage in
                guard let before = passagesBefore[passage.id] else { return .added(passage, actTitle: act.title) }
                return before == passage ? nil : .edited(before: before, after: passage, actTitle: act.title)
            }
        }
        return present + losses(since: old)
            + rules.filter { !old.rules.contains($0) }.map(BookChange.newRule)
            + old.rules.filter { !rules.contains($0) }.map(BookChange.removedRule)
    }

    private func losses(since old: Book) -> [BookChange] {
        let acts = Set(acts.map(\.id))
        let passages = Set(passages.map(\.id))
        return old.acts.flatMap { act -> [BookChange] in
            let closing: [BookChange] = acts.contains(act.id) ? [] : [.removedAct(id: act.id, title: act.title)]
            return closing + act.passages.filter { !passages.contains($0.id) }.map { .removed($0, actTitle: act.title) }
        }
    }
}

public extension BookChange {
    /// The passage that is new or different, or nil when the change is not on a page of the new version.
    var passageID: Passage.ID? {
        switch self {
        case .added(let passage, _): passage.id
        case .edited(_, let after, _): after.id
        default: nil
        }
    }

    /// The passage of the old version that this changes or takes out.
    var formerPassageID: Passage.ID? {
        switch self {
        case .edited(let before, _, _): before.id
        case .removed(let passage, _): passage.id
        default: nil
        }
    }
}
