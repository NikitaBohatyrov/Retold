import Domain
import PreviewSupport

/// Loses the connection during the first download only.
actor FailingOnceSpeechModels: SpeechModels {
    private let played = PlayedSpeechModels(step: .zero)
    private var hasFailed = false

    func languages() async -> [String] { await played.languages() }

    func state(for language: String) async -> SpeechModelState { await played.state(for: language) }

    func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        guard hasFailed else {
            hasFailed = true
            throw DomainError.speechModelMissing
        }
        try await played.prepare(language, onProgress: onProgress)
    }
}
