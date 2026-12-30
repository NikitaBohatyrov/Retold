import DesignSystem
import SwiftUI

/// One step at a time, with the buttons that lead on always in reach.
struct OnboardingView: View {
    @Bindable var coordinator: OnboardingCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height * 1.1
            TabView(selection: $coordinator.step) {
                ForEach(OnboardingStep.allCases) { step in
                    OnboardingPage(step: step, isWide: isWide, coordinator: coordinator).tag(step)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .safeAreaInset(edge: .bottom) { controls }
        .background(Color.page)
        .task { await coordinator.speech.loadLanguages() }
        // The last step is there at once, and changes when the account is known. iOS may forget it while the app is in
        // the background, so it is looked for again after that.
        .task(id: needsAI) { if needsAI { await coordinator.findAI() } }
    }

    private var isLast: Bool { coordinator.step.next == nil }
    private var needsAI: Bool { isLast && scenePhase == .active }

    private var controls: some View {
        HStack {
            Button("Skip", action: coordinator.skip).buttonStyle(.borderless)
                .accessibilityShowsLargeContentViewer()
                .opacity(isLast ? 0 : 1).disabled(isLast).accessibilityHidden(isLast)
            Spacer()
            Button {
                withAnimation(reduceMotion || isLast ? nil : Motion.layout) { coordinator.goOn() }
            } label: {
                Text(isLast ? "Start" : "Continue").fixedSize().frame(minWidth: 96)
            }
            .mainButton().accessibilityShowsLargeContentViewer()
        }
        .controlSize(.large)
        // Like the system's bars, this one is always there, so it stops growing before it covers the step. A long
        // press shows its words large.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, Spacing.l).padding(.bottom, Spacing.s)
    }
}
