import DesignSystem
import SwiftUI

/// One step at a time: something to try, and a few words on what it is. Side by side where there is room for it.
struct OnboardingView: View {
    let coordinator: OnboardingCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = OnboardingStep.language

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height * 1.1
            TabView(selection: $step) {
                ForEach(OnboardingStep.allCases) { step in
                    page(step, isWide: isWide).tag(step)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .safeAreaInset(edge: .bottom) { controls }
        .background(Color.page)
        .task { await coordinator.speech.loadLanguages() }
        .onChange(of: step) { left, _ in
            if left == .language { coordinator.leftLanguage() }
        }
    }

    private func page(_ step: OnboardingStep, isWide: Bool) -> some View {
        let layout = isWide ? AnyLayout(HStackLayout(spacing: Spacing.xl)) : AnyLayout(VStackLayout(spacing: Spacing.l))
        return ScrollView {
            layout {
                demo(step).frame(maxWidth: 440).frame(height: isWide ? 300 : 340)
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text(step.title).font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(step.text).font(.body).foregroundStyle(.secondary)
                    if step == .language { LanguageChoice(speech: coordinator.speech).padding(.top, Spacing.xs) }
                    if step == .connect { connection.padding(.top, Spacing.xs) }
                }
                .frame(maxWidth: 440, alignment: .leading)
            }
            .foregroundStyle(Color.ink)
            .padding(Spacing.l)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
    }

    @ViewBuilder private func demo(_ step: OnboardingStep) -> some View {
        switch step {
        case .language: CoverDemo()
        case .tell: TellingDemo(isActive: self.step == .tell)
        case .shape: ToneDemo()
        case .hold: OpeningDemo()
        case .connect: PagesDemo()
        }
    }

    private var connection: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            if coordinator.isAIConnected() {
                Label("Your AI is connected", systemImage: "checkmark.circle.fill")
            } else {
                Button("Connect your AI") { coordinator.isConnecting = true }
                    .buttonStyle(.bordered).controlSize(.large)
                Text("You can also do this when you make your first book.").font(.footnote).foregroundStyle(.secondary)
            }
            SpeechStatus(speech: coordinator.speech)
        }
    }

    private var controls: some View {
        HStack {
            if step != .connect {
                Button("Skip") { step = .connect }.buttonStyle(.borderless)
            }
            Spacer()
            Button {
                if let next = step.next { withAnimation(reduceMotion ? nil : Motion.layout) { step = next } } else { coordinator.finish() }
            } label: {
                Text(step == .connect ? "Start" : "Continue").frame(minWidth: 96)
            }
            .buttonStyle(.glassProminent)
        }
        .controlSize(.large)
        .padding(.horizontal, Spacing.l).padding(.bottom, Spacing.s)
    }
}
