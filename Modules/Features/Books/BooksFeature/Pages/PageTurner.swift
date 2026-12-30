import Publishing
import SwiftUI

/// Turns pages without a swipe: with VoiceOver, Voice Control, Switch Control or the arrow keys.
struct PageTurner: View {
    /// The pages in view.
    let pages: ArraySlice<BookPage>
    let onTurn: (_ steps: Int) -> Void

    var body: some View {
        Color.clear.frame(height: 32)
            .accessibilityElement()
            .accessibilityLabel("Page")
            .accessibilityValue(value)
            .accessibilityHint("Turns the pages")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: onTurn(1)
                case .decrement: onTurn(-1)
                @unknown default: break
                }
            }
            .accessibilityAction(named: "Next page") { onTurn(1) }
            .accessibilityAction(named: "Previous page") { onTurn(-1) }
            .allowsHitTesting(false)
            .background {
                Group {
                    Button("Next page") { onTurn(1) }.keyboardShortcut(.rightArrow, modifiers: [])
                    Button("Previous page") { onTurn(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
                }
                .opacity(0).accessibilityHidden(true).allowsHitTesting(false)
            }
            .onChange(of: pages.first?.id) { AccessibilityNotification.PageScrolled(value).post() }
    }

    private var value: String {
        if pages.contains(where: { $0.content == .cover }) { return String(localized: "Cover") }
        let numbers = pages.compactMap(\.number)
        guard let first = numbers.first else { return String(localized: "Title page") }
        guard let last = numbers.last, last != first else { return first.formatted() }
        return String(localized: "\(first) and \(last)")
    }
}
