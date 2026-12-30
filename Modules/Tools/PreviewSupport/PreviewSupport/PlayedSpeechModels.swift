import Domain
import Foundation

#if DEBUG
/// Knows a few languages, with one model for them all. It only pretends to download it.
public actor PlayedSpeechModels: SpeechModels {
    /// The languages a download was started for, oldest first.
    public private(set) var prepared: [String] = []
    private var isReady: Bool
    private let step: Duration
    private var failures: [any Error]
    private let gate: PlayedGate?

    /// `gate` holds each download halfway.
    public init(
        isReady: Bool = false, step: Duration = .milliseconds(300), failures: [any Error] = [],
        gate: PlayedGate? = nil
    ) {
        self.isReady = isReady
        self.step = step
        self.failures = failures
        self.gate = gate
    }

    public func languages() -> [String] { ["en", "ru", "uk"] }

    public func state(for language: String) -> SpeechModelState {
        guard languages().contains(where: language.hasPrefix) else { return .unsupported }
        return isReady ? .ready : .download(megabytes: 217)
    }

    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        prepared.append(language)
        for share in 1...20 {
            try await Task.sleep(for: step)
            onProgress(Double(share) / 20)
            if share == 10 { await gate?.pass() }
        }
        if !failures.isEmpty { throw failures.removeFirst() }
        isReady = true
    }
}
#endif
