import DesignSystem
import Domain
import SwiftUI

public extension CoverStyle {
    var cloth: Color {
        switch self {
        case .oxblood: .clothOxblood
        case .marigold: .clothMarigold
        case .moss: .clothMoss
        case .dusk: .clothDusk
        case .walnut: .clothWalnut
        }
    }

    var name: String {
        switch self {
        case .oxblood: String(localized: "Oxblood")
        case .marigold: String(localized: "Marigold")
        case .moss: String(localized: "Moss")
        case .dusk: String(localized: "Dusk")
        case .walnut: String(localized: "Walnut")
        }
    }
}
