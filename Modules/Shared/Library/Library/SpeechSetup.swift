import Domain
import Foundation
import Observation

/// The language stories are told in, and the speech model that writes them down, which is the same for every language.
/// It outlives every screen, so a download goes on while the reader does something else.
@Observable
public final class SpeechSetup {
    public struct Language: Identifiable, Hashable {
        public let id: String
        public let name: String
    }

    public enum Phase: Equatable {
        case checking
        /// The model still has to be downloaded.
        case missing(megabytes: Int)
        /// The share that is downloaded. At 1 the model is being fitted to the device, which can take a minute.
        case preparing(Double)
        case ready
        case failed(DomainError)
    }

    private static let key = "recordingLanguage"
    /// Whether a download was started and has not ended well yet.
    private static let unfinishedKey = "unfinishedSpeechDownload"

    public private(set) var phase = Phase.checking
    public private(set) var languages: [Language] = []
    /// Only a language someone picks is kept. Until then it follows the phone's.
    public var language: String {
        get { current }
        set {
            current = newValue
            defaults.set(newValue, forKey: Self.key)
        }
    }

    private var current: String
    @ObservationIgnored private let models: any SpeechModels
    @ObservationIgnored private let defaults: UserDefaults
    /// The phone's languages, the most wanted first.
    @ObservationIgnored private let preferred: [String]

    public init(
        models: any SpeechModels, defaults: UserDefaults = .standard,
        preferred: [String] = Locale.preferredLanguages
    ) {
        self.models = models
        self.defaults = defaults
        self.preferred = preferred
        current = defaults.string(forKey: Self.key) ?? preferred.first ?? "en"
    }

    public func loadLanguages() async {
        guard languages.isEmpty else { return }
        let offered = Set(await models.languages())
        let familiar = [current] + preferred + ["en"]
        current = familiar.lazy.compactMap { Self.tag(of: $0, among: offered) }.first ?? offered.min() ?? current
        languages = offered.map {
            Language(id: $0, name: Locale.current.localizedString(forIdentifier: $0) ?? $0)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Finds out whether stories can be written down right away. The model may also have come with a recording that
    /// needed it.
    public func check() async {
        await loadLanguages()
        let known = phase
        switch known {
        case .preparing, .ready: return
        case .checking, .missing, .failed: break
        }
        let state = await models.state(for: language)
        guard phase == known else { return }
        switch state {
        case .ready: phase = .ready
        // A failure is shown until the download is tried again.
        case .download(let megabytes):
            if case .failed = known { return }
            phase = .missing(megabytes: megabytes)
        case .unsupported: phase = .failed(.languageNotSupported)
        }
    }

    /// Downloads the model unless it is there or on its way.
    public func prepare() async {
        await check()
        switch phase {
        case .missing, .failed: break
        case .checking, .preparing, .ready: return
        }
        phase = .preparing(0)
        defaults.set(true, forKey: Self.unfinishedKey)
        // A task of its own, so a screen that closes doesn't stop the download.
        await Task { await fetch() }.value
    }

    /// Takes up a download that the app was closed on, or that failed. Without one it only checks.
    public func resume() async {
        await check()
        guard phase != .ready else { return defaults.removeObject(forKey: Self.unfinishedKey) }
        if defaults.bool(forKey: Self.unfinishedKey) { await prepare() }
    }

    private func fetch() async {
        do {
            try await models.prepare(language) { [weak self] share in
                Task { @MainActor in self?.progressed(to: share) }
            }
            defaults.removeObject(forKey: Self.unfinishedKey)
            phase = .ready
        } catch {
            phase = .failed(DomainError(error, otherwise: .speechModelMissing))
        }
    }

    /// Why the speech model isn't here, and what to do about it.
    public static func explanation(of failure: DomainError) -> String {
        switch failure {
        case .diskFull:
            String(localized: """
            The speech model needs about 600 MB of free space while it is set up. Make some room and try again.
            """)
        case .speechModelNotReady: String(localized: "The speech model couldn't be set up. Try again.")
        case .languageNotSupported: String(localized: "Retold can't write that language down yet.")
        default:
            String(localized: "The speech model couldn't be downloaded. Check that this phone is online and try again.")
        }
    }

    /// The offered language that is the same as `language`, which may name a region or be an older code.
    private static func tag(of language: String, among offered: Set<String>) -> String? {
        if offered.contains(language) { return language }
        let code = Locale(identifier: language).language.languageCode?.identifier(.alpha2)
        return code.flatMap { offered.contains($0) ? $0 : nil }
    }

    private func progressed(to share: Double) {
        guard case .preparing(let known) = phase else { return }
        phase = .preparing(max(known, min(share, 1)))
    }
}
