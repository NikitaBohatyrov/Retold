/// What this device needs before a story can be written down: a speech model, the same one for every language.
public protocol SpeechModels: Sendable {
    /// Every language a story can be told in, as BCP 47 tags.
    func languages() async -> [String]
    func state(for language: String) async -> SpeechModelState
    /// Downloads the model and gets it ready. `onProgress` gets the share that is downloaded, from 0 to 1. After 1 the
    /// model is still being fitted to the device, which can take a minute.
    func prepare(_ language: String, onProgress: @escaping @Sendable (Double) -> Void) async throws
}

public enum SpeechModelState: Equatable, Sendable {
    case ready
    case download(megabytes: Int)
    /// The model doesn't know the language.
    case unsupported
}
