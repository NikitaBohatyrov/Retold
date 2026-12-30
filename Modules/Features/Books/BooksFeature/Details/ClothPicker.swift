import DesignSystem
import Domain
import Publishing
import SwiftUI

/// Swatches of the cloths a book can be bound in.
struct ClothPicker: View {
    @Binding var selection: CoverStyle

    var body: some View {
        HStack {
            ForEach(CoverStyle.allCases) { style in
                Button { selection = style } label: {
                    RoundedRectangle(cornerRadius: 8).fill(style.cloth)
                        .overlay {
                            if style == selection {
                                Image(systemName: "checkmark").font(.headline).foregroundStyle(.white)
                            }
                        }
                        .frame(height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(style.name)
                .accessibilityAddTraits(style == selection ? .isSelected : [])
            }
        }
    }
}
