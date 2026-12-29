import DesignSystem
import SwiftUI

/// Keeps or drops a draft, and shows the book as it was to compare.
struct ReviewBar: View {
    @Binding var showsBefore: Bool
    let canCompare: Bool
    let isSaving: Bool
    /// Goes on with work that is not finished, which then is what the bar is about.
    var onContinue: (() -> Void)?
    let onDiscard: () -> Void
    let onKeep: () async -> Void

    var body: some View {
        GlassEffectContainer(spacing: Spacing.s) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.s) { buttons }.fixedSize()
                VStack(spacing: Spacing.s) { buttons }
            }
            .controlSize(.large)
            .disabled(isSaving)
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("Discard", action: onDiscard).buttonStyle(.glass)
        if canCompare {
            Toggle("Before", isOn: $showsBefore).toggleStyle(.button).buttonStyle(.glass)
        }
        if let onContinue {
            keep.buttonStyle(.glass)
            Button("Continue", action: onContinue).mainButton()
        } else {
            keep.mainButton()
        }
    }

    private var keep: some View {
        Button("Keep") { Task { await onKeep() } }
    }
}
