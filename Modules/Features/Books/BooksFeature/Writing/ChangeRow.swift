import DesignSystem
import Domain
import SwiftUI

/// One proposed change. An edited passage can be compared with what it replaces.
struct ChangeRow: View {
    let change: BookChange
    @State private var isShowingBefore = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            switch change {
            case .newAct(_, let title):
                Text("New chapter").font(.footnote).foregroundStyle(.secondary)
                Text(title).font(.system(.title2, design: .serif)).accessibilityAddTraits(.isHeader)
            case .added(let passage, let act):
                Text("New in “\(act)”").font(.footnote).foregroundStyle(.secondary)
                Text(passage.text).font(.system(.body, design: .serif))
            case .edited(let before, let after, let act):
                Text("Changed in “\(act)”").font(.footnote).foregroundStyle(.secondary)
                Text(after.text).font(.system(.body, design: .serif))
                DisclosureGroup("Before", isExpanded: $isShowingBefore) {
                    Text(before.text).font(.system(.callout, design: .serif)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.subheadline)
            }
        }
        .padding(.vertical, Spacing.xs)
    }
}
