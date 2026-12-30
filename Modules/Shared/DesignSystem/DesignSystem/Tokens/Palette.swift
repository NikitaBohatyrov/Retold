import SwiftUI

/// The app's own colours. Everything else uses the system's.
public extension Color {
    /// The colour of a told moment: anything that plays the teller's voice.
    static let thread = Color("Thread", bundle: .module)
    static let page = Color("Page", bundle: .module)
    static let ink = Color("Ink", bundle: .module)

    static let clothOxblood = Color("ClothOxblood", bundle: .module)
    static let clothMarigold = Color("ClothMarigold", bundle: .module)
    static let clothMoss = Color("ClothMoss", bundle: .module)
    static let clothDusk = Color("ClothDusk", bundle: .module)
    static let clothWalnut = Color("ClothWalnut", bundle: .module)
}
