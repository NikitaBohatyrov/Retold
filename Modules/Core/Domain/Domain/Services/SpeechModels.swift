/// The speech models on this device, which have to be there before a story can be written down.
public protocol SpeechModels: Sendable {
    /// Every language a story can be told in, as BCP 47 tags.
    func languages() async -> [String]
    func state(for language: String) async -> SpeechModelState
    /// Downloads what `language` needs. `onProgress` gets the share that is done, from 0 to 1.
    func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws
}

public enum SpeechModelState: Equatable, Sendable {
    case ready
    /// The system fetches its own model, which it shares between apps.
    case system
    case download(megabytes: Int)
    /// Nothing on this device can write the language down.
    case unsupported
}
