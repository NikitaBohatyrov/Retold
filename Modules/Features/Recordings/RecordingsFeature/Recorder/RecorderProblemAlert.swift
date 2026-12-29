import Library
import SwiftUI

extension View {
    /// Says what went wrong with the story being told, and offers what keeps the most of it.
    func recorderProblem(of viewModel: RecorderViewModel) -> some View {
        modifier(RecorderProblemAlert(viewModel: viewModel))
    }
}

private struct RecorderProblemAlert: ViewModifier {
    @Bindable var viewModel: RecorderViewModel

    func body(content: Content) -> some View {
        content.alert(
            viewModel.problem?.title ?? "", isPresented: $viewModel.problem.isPresent, presenting: viewModel.problem
        ) { problem in
            switch problem {
            case .cantStart: Button("Close") { Task { await viewModel.discard() } }
            case .cantGoOn: Button("OK") {}
            case .brokeDown: Button("Finish") { Task { await viewModel.finish() } }
            case .cantDelete:
                Button("Try again") { Task { await viewModel.discard() } }
                Button("Close", role: .cancel, action: viewModel.close)
            }
        } message: { Text($0.message) }
    }
}

private extension RecorderViewModel.Problem? {
    /// Dismissing an alert sets this to false.
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}

extension RecorderViewModel.Problem {
    var title: String {
        switch self {
        case .cantStart: String(localized: "Can't record")
        case .cantGoOn: String(localized: "Can't go on yet")
        case .brokeDown: String(localized: "The recording stopped")
        case .cantDelete: String(localized: "Couldn't discard the story")
        }
    }

    var message: String {
        switch self {
        case .cantStart(let error): error.explanation
        case .cantGoOn:
            String(localized: """
            Something else is using the microphone, such as a phone call. What you told is kept. Try again when it is \
            free, or finish here.
            """)
        case .brokeDown:
            String(localized: "The iPhone stopped it, maybe because it is full. Everything until then is kept.")
        case .cantDelete: String(localized: "It would be back in your recordings the next time you open Retold.")
        }
    }
}
