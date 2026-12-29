import DesignSystem
import SwiftUI

/// A page of the sample book.
struct SamplePage: View {
    let title: String?
    let text: String
    var isMarked = false
    var isCentred = false

    var body: some View {
        VStack(alignment: isCentred ? .center : .leading, spacing: Spacing.s) {
            if let title { Text(title).font(.system(.headline, design: .serif)) }
            Text(text).font(.system(.callout, design: .serif)).italic(isCentred)
                .contentTransition(.opacity)
                .background {
                    if isMarked {
                        RoundedRectangle(cornerRadius: 6).fill(Color.thread.opacity(0.16)).padding(-Spacing.xxs)
                    }
                }
        }
        .minimumScaleFactor(0.5)
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isCentred ? .center : .topLeading)
        .foregroundStyle(Color.ink)
        .background(Color.page)
        .clipShape(.rect(cornerRadius: 3))
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
    }
}
