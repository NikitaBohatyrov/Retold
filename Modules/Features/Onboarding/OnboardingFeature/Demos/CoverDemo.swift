import Publishing
import SwiftUI

/// The book that is still to be written.
struct CoverDemo: View {
    var body: some View {
        CoverView(title: String(localized: "My Life"), author: "", style: .oxblood, photo: nil)
            .clipShape(.rect(cornerRadius: 4))
            .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
            .padding(.vertical, 12)
            .accessibilityHidden(true)
    }
}
