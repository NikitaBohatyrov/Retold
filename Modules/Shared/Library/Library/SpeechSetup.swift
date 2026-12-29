import Domain
import Foundation
import Observation

/// The language stories are told in, and the download of the speech model it needs. It outlives every screen, so a
/// download goes on while the reader does something else.
@Observable
public final class SpeechSetup {
    public struct Language: Identifiable, Hashable {
        public let id: String
        public let name: String
    }

    public enum Phase: Equatable {
        case checking
        /// The model still has to be downloaded. The size is known for models that aren't the system's.
        case missing(megabytes: Int?)
        case preparing(Double)
        case ready
        case failed
    }

    private static let key = "recordingLanguage"

    public private(set) var phase = Phase.checking
    public private(set) var languages: [Language] = []
    public var language: String {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language, forKey: Self.key)
            phase = .checking
        }
    }

    @ObservationIgnored private let models: any SpeechModels
    @ObservationIgnored private let defaults: UserDefaults

    public init(models: any SpeechModels, defaults: UserDefaults = .standard) {
        self.models = models
        self.defaults = defaults
        language = defaults.string(forKey: Self.key) ?? Locale.preferredLanguages.first ?? "en-US"
    }

    public func loadLanguages() async {
        guard languages.isEmpty else { return }
        let all = Set(await models.languages())
        // "ru-UA" is written with the same model as "ru".
        if !all.contains(language), let code = Locale(identifier: language).language.languageCode?.identifier,
           all.contains(code) {
            language = code
        }
        languages = all.union([language]).map {
            Language(id: $0, name: Locale.current.localizedString(forIdentifier: $0) ?? $0)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Finds out whether the language can be transcribed right away.
    public func check() async {
        guard phase == .checking else { return }
        let checked = language
        let state = await models.state(for: checked)
        guard checked == language, phase == .checking else { return }
        phase = switch state {
        case .ready: .ready
        case .system: .missing(megabytes: nil)
        case .download(let megabytes): .missing(megabytes: megabytes)
        }
    }

    /// Downloads the model unless it is there or on its way.
    public func prepare() async {
        await check()
        switch phase {
        case .missing, .failed: break
        case .checking, .preparing, .ready: return
        }
        let wanted = language
        phase = .preparing(0)
        do {
            try await models.prepare(wanted) { [weak self] share in
                Task { @MainActor in self?.progressed(to: share, for: wanted) }
            }
            if wanted == language { phase = .ready }
        } catch {
            if wanted == language { phase = .failed }
        }
    }

    private func progressed(to share: Double, for wanted: String) {
        guard wanted == language, case .preparing(let known) = phase else { return }
        phase = .preparing(max(known, min(share, 1)))
    }
}
