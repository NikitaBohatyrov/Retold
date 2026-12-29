import Domain
import Foundation

#if DEBUG
/// English is there already. Russian and Ukrainian have to be downloaded, which this only pretends to do, and nothing
/// understands any other language.
public actor PlayedSpeechModels: SpeechModels {
    /// The languages a download was started for, oldest first.
    public private(set) var prepared: [String] = []
    private var downloaded: Set<String> = []
    private let step: Duration
    private var failures: [any Error]
    private let gate: PlayedGate?

    /// `gate` holds each download halfway.
    public init(step: Duration = .milliseconds(300), failures: [any Error] = [], gate: PlayedGate? = nil) {
        self.step = step
        self.failures = failures
        self.gate = gate
    }

    public func languages() -> [String] { ["en-GB", "en-US", "ru", "uk"] }

    public func state(for language: String) -> SpeechModelState {
        switch language.prefix(2) {
        case "en": .ready
        case "ru", "uk": downloaded.contains(language) ? .ready : .download(megabytes: 217)
        default: .unsupported
        }
    }

    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        prepared.append(language)
        for share in 1...20 {
            try await Task.sleep(for: step)
            onProgress(Double(share) / 20)
            if share == 10 { await gate?.pass() }
        }
        if !failures.isEmpty { throw failures.removeFirst() }
        downloaded.insert(language)
    }
}
#endif
