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
    /// The language whose download was started and has not ended well yet.
    private static let unfinishedKey = "unfinishedSpeechDownload"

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
        let asked = language
        let usable = await usable(asked, among: all)
        guard languages.isEmpty else { return }
        if language == asked { language = usable }
        languages = all.union([language]).map {
            Language(id: $0, name: Locale.current.localizedString(forIdentifier: $0) ?? $0)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Finds out whether the language can be transcribed right away.
    public func check() async {
        // The phone's own language may be one that nothing here understands. Then another one is chosen first.
        await loadLanguages()
        guard phase == .checking else { return }
        let checked = language
        let state = await models.state(for: checked)
        guard checked == language, phase == .checking else { return }
        phase = switch state {
        case .ready: .ready
        case .system: .missing(megabytes: nil)
        case .download(let megabytes): .missing(megabytes: megabytes)
        case .unsupported: .failed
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
        defaults.set(wanted, forKey: Self.unfinishedKey)
        // A task of its own, so a screen that closes doesn't stop the download.
        await Task { await fetch(wanted) }.value
    }

    /// Takes up a download that the app was closed on, or that failed.
    public func resume() async {
        guard let unfinished = defaults.string(forKey: Self.unfinishedKey) else { return }
        guard unfinished == language else { return defaults.removeObject(forKey: Self.unfinishedKey) }
        await prepare()
        if phase == .ready { defaults.removeObject(forKey: Self.unfinishedKey) }
    }

    private func fetch(_ wanted: String) async {
        var end = Phase.ready
        do {
            try await models.prepare(wanted) { [weak self] share in
                Task { @MainActor in self?.progressed(to: share, for: wanted) }
            }
            if defaults.string(forKey: Self.unfinishedKey) == wanted {
                defaults.removeObject(forKey: Self.unfinishedKey)
            }
        } catch {
            end = .failed
        }
        if wanted == language { phase = end }
    }

    /// The language itself when a story can be told in it, or else the closest one that is offered.
    private func usable(_ language: String, among all: Set<String>) async -> String {
        if all.contains(language) { return language }
        // "ru-UA" is written with the same model as "ru".
        if let code = Locale(identifier: language).language.languageCode?.identifier, all.contains(code) { return code }
        if await models.state(for: language) != .unsupported { return language }
        let familiar = Locale.preferredLanguages + ["en-US"]
        return familiar.first(where: all.contains) ?? all.min() ?? language
    }

    private func progressed(to share: Double, for wanted: String) {
        guard wanted == language, case .preparing(let known) = phase else { return }
        phase = .preparing(max(known, min(share, 1)))
    }
}
