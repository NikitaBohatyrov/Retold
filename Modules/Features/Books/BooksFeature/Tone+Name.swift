import Domain
import Foundation

extension Tone {
    var name: String {
        switch self {
        case .faithful: String(localized: "As I told it")
        case .warm: String(localized: "Warm")
        case .direct: String(localized: "Direct")
        case .dramatic: String(localized: "Dramatic")
        case .playful: String(localized: "Playful")
        }
    }
}
