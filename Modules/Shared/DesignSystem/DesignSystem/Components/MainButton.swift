import SwiftUI

public extension View {
    /// The one button a screen is about, in the cloth of the app's cover. The accent colour is light in dark mode, so
    /// that it can be read as text, and white words on it could not be.
    func mainButton() -> some View {
        buttonStyle(.glassProminent).tint(.clothOxblood).foregroundStyle(.white)
    }
}
