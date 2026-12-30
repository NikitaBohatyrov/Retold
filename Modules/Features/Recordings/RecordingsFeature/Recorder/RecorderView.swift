import DesignSystem
import SwiftUI

/// Where a story is told. It starts recording at once and shows little, so the teller can look away.
struct RecorderView: View {
    @State private var viewModel: RecorderViewModel
    @State private var isConfirmingDiscard = false

    init(viewModel: RecorderViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            Text(viewModel.prompt)
                .font(.system(.title, design: .serif)).multilineTextAlignment(.center).padding(.horizontal, Spacing.l)
            VoiceThread(levels: viewModel.levels).frame(height: 96).accessibilityHidden(true)
            Text(viewModel.elapsed.clock)
                .font(.system(.largeTitle, design: .rounded)).monospacedDigit()
                .contentTransition(.numericText())
                .accessibilityLabel("Recorded \(viewModel.elapsed.spokenDuration)")
            Spacer()
            GlassEffectContainer(spacing: Spacing.m) {
                HStack(spacing: Spacing.m) {
                    Button(
                        viewModel.isPaused ? "Go on" : "Pause",
                        systemImage: viewModel.isPaused ? "mic.fill" : "pause.fill", action: viewModel.togglePause
                    )
                    .buttonStyle(.glass)
                    .disabled(viewModel.isBroken)
                    Button("Finish", systemImage: "checkmark") { Task { await viewModel.finish() } }
                        .mainButton()
                }
                .controlSize(.extraLarge)
                .disabled(!viewModel.isActive)
            }
        }
        .padding(.bottom, Spacing.l)
        .frame(maxWidth: .infinity)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Discard", systemImage: "xmark") { isConfirmingDiscard = true }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu("Language", systemImage: "globe") {
                    Picker("Language", selection: $viewModel.language) {
                        ForEach(viewModel.languages) { Text($0.name).tag($0.id) }
                    }
                }
            }
        }
        .interactiveDismissDisabled()
        .task { await viewModel.start() }
        .sensoryFeedback(.start, trigger: viewModel.isActive) { _, active in active }
        .confirmationDialog("Discard this story?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { Task { await viewModel.discard() } }
            Button("Keep recording", role: .cancel) {}
        }
        .onChange(of: viewModel.isBroken) { if viewModel.isBroken { viewModel.recorderBrokeDown() } }
        // The teller looks away, so a story that stands still has to be felt.
        .sensoryFeedback(.warning, trigger: viewModel.isPaused || viewModel.isBroken) { _, stopped in stopped }
        .recorderProblem(of: viewModel)
    }
}
