import DesignSystem
import SwiftUI

/// Something to try, and a few words on what it is. Side by side where there is room for it.
struct OnboardingPage: View {
    let step: OnboardingStep
    let isWide: Bool
    let coordinator: OnboardingCoordinator
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ScrollView {
            layout {
                if textSize.isAccessibilitySize {
                    // A demo fills more than a screen now, so what it is about has to come before it.
                    words
                    demo
                } else {
                    demo.frame(maxWidth: 440)
                    words.frame(maxWidth: 440)
                }
            }
            .foregroundStyle(Color.ink)
            .padding(Spacing.l)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
    }

    /// Half a screen holds only a word or two per line at the largest sizes, so those always get the full width.
    private var layout: AnyLayout {
        isWide && !textSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(spacing: Spacing.xl)) : AnyLayout(VStackLayout(spacing: Spacing.l))
    }

    private var demoHeight: CGFloat { isWide ? 300 : 340 }

    /// Books are pictures and keep their size. Everything with text to read grows with it.
    @ViewBuilder private var demo: some View {
        switch step {
        case .language: CoverDemo().frame(height: demoHeight)
        case .tell: RoomForContent(atLeast: demoHeight) { TellingDemo(isActive: coordinator.step == .tell) }
        case .shape: RoomForContent(atLeast: demoHeight) { ToneDemo() }
        case .hold: OpeningDemo().frame(height: demoHeight)
        case .connect: RoomForContent(atLeast: demoHeight) { PagesDemo() }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(step.title).font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
            Text(step.text).font(.body).foregroundStyle(.secondary)
            if step == .language { LanguageChoice(speech: coordinator.speech).padding(.top, Spacing.xs) }
            if step == .connect { AIChoice(coordinator: coordinator).padding(.top, Spacing.xs) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
