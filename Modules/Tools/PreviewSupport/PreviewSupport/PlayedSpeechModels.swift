import Domain
import Foundation

#if DEBUG
/// English is there already. Every other language has to be downloaded, which this only pretends to do.
public struct PlayedSpeechModels: SpeechModels {
    private let step: Duration
    private let fails: Bool

    public init(step: Duration = .milliseconds(300), fails: Bool = false) {
        self.step = step
        self.fails = fails
    }

    public func languages() async -> [String] { ["en-GB", "en-US", "ru", "uk"] }

    public func state(for language: String) async -> SpeechModelState {
        language.hasPrefix("en") ? .ready : .download(megabytes: 217)
    }

    public func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        if fails { throw DomainError.speechModelMissing }
        for share in 1...20 {
            try await Task.sleep(for: step)
            onProgress(Double(share) / 20)
        }
    }
}
#endif
