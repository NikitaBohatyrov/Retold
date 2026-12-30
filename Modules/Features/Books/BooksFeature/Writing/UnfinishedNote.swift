import SwiftUI

/// Says that a draft is not all of what was asked, why, and what can be done about it.
struct UnfinishedNote: View {
    let text: String
    /// Set when the account is what the rest waits for.
    let onConnect: (() -> Void)?

    var body: some View {
        DraftNote(title: "Not all of it is written") {
            Text(text).font(.callout)
            if let onConnect {
                Button("Open AI Connect", systemImage: "sparkles", action: onConnect).font(.callout)
                    .frame(minHeight: 44)
            }
        }
        // It takes the place of the progress, which nobody listening would otherwise notice.
        .onAppear { AccessibilityNotification.Announcement(text).post() }
    }
}
