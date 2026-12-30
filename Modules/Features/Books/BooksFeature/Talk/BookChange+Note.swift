import Domain
import Foundation

extension [BookChange] {
    /// The changes no mark on a page of the draft can show, in words.
    var unseen: [String] {
        let lostActs = Set(compactMap { if case .removedAct(_, let title) = $0 { title } else { nil } })
        return compactMap { change in
            switch change {
            case .newAct, .added, .edited: nil
            // A chapter that is gone says so once, for all its passages.
            case .removed(_, let act) where lostActs.contains(act): nil
            case .removed(let passage, let act):
                String(localized: "Taken out of “\(act)”: \(BookContext.opening(passage.text, words: 8))")
            case .removedAct(_, let title): String(localized: "Chapter taken out: “\(title)”")
            case .renamedAct(_, let before, let after): String(localized: "“\(before)” is now “\(after)”")
            case .newRule(let rule): String(localized: "New rule: \(rule)")
            case .removedRule(let rule): String(localized: "Rule ended: \(rule)")
            }
        }
    }
}
