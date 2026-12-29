import DesignSystem
import SwiftUI

/// A page of the sample book, with room for buttons under its text.
struct SamplePage<Footer: View>: View {
    let title: String?
    let text: String
    var isMarked = false
    var isCentred = false
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: Spacing.s) {
            words.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isCentred ? .center : .topLeading)
            footer.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(Spacing.m)
        .foregroundStyle(Color.ink)
        .background(Color.page)
        .clipShape(.rect(cornerRadius: 3))
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
    }

    private var words: some View {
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
    }
}

extension SamplePage where Footer == EmptyView {
    init(title: String?, text: String, isCentred: Bool = false) {
        self.init(title: title, text: text, isCentred: isCentred) { EmptyView() }
    }
}
