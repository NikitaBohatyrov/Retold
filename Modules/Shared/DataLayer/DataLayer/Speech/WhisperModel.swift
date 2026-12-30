import Domain
import Foundation
import WhisperKit

/// Keeps the Whisper model on this device. Everyone who needs it waits for the same download, and sees how far it is.
public actor WhisperModel {
    /// Puts the model in its folder and makes sure that it loads. Progress 1 means that only the loading is left.
    typealias Fetch = @Sendable (_ onProgress: @escaping @Sendable (Double) -> Void) async throws -> Void

    /// Whisper "small", compressed: 217 MB instead of 486.
    public static let compressedSmall = "openai_whisper-small_216MB"
    static let megabytes = 217

    private let root: URL
    private let variant: String
    private let fetch: Fetch
    private var download: Task<Void, Never>?
    private var share = 0.0
    private var waiting: [UUID: AsyncThrowingStream<Double, any Error>.Continuation] = [:]

    public init(
        root: URL = .applicationSupportDirectory.appending(path: "Whisper"), variant: String = compressedSmall
    ) {
        self.init(root: root, variant: variant) {
            try await WhisperDownload(root: root, variant: variant)(onProgress: $0)
        }
    }

    init(root: URL, variant: String, fetch: @escaping Fetch) {
        self.root = root
        self.variant = variant
        self.fetch = fetch
    }

    var isReady: Bool { FileManager.default.fileExists(atPath: marker.path(percentEncoded: false)) }

    /// The folder of the model, once it is there. Every caller gets the progress, also of a download that someone else
    /// started. Cancelling one stops its waiting and not the download.
    func folder(onProgress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> URL {
        let folder = WhisperDownload.folder(of: variant, in: root)
        if isReady { return folder }
        let id = UUID()
        let (progress, caller) = AsyncThrowingStream.makeStream(
            of: Double.self, bufferingPolicy: .bufferingNewest(1)
        )
        waiting[id] = caller
        defer { waiting[id] = nil }
        if download == nil { start() }
        caller.yield(share)
        for try await share in progress { onProgress(share) }
        // A cancelled wait ends the loop just like a finished download.
        try Task.checkCancellation()
        return folder
    }

    /// Loads the model for one job. It is not kept: it takes a few hundred megabytes, and no two jobs may share it.
    ///
    /// One that doesn't load is no longer trusted, so that the next one who needs it has it checked and repaired.
    nonisolated func load() async throws -> sending WhisperKit {
        let folder = try await folder()
        do {
            return try await WhisperDownload.load(from: folder, root: root)
        } catch let error as CancellationError {
            throw error
        } catch {
            let failure = WhisperDownload.explained(error)
            if failure == .speechModelNotReady { await distrust() }
            throw failure
        }
    }

    private func distrust() { try? FileManager.default.removeItem(at: marker) }

    /// Written last, so a download that was cut short is not taken for a model.
    private var marker: URL { root.appending(path: "\(variant).ready") }

    /// Written when the files were thrown away because no model came of them.
    private var repair: URL { root.appending(path: "\(variant).repair") }

    /// The files are all there and still no model. One of them may be damaged, and a download keeps the files it has,
    /// so they are thrown away. When that didn't help either, it isn't the files: on some device the model may never load,
    /// and every story that waits for it would download it again. So it is done once a day at most.
    private func clearForRepair() {
        let last = try? FileManager.default.attributesOfItem(atPath: repair.path(percentEncoded: false))[.creationDate]
        if let last = last as? Date, last.timeIntervalSinceNow > -86_400 { return }
        try? FileManager.default.removeItem(at: repair)
        guard (try? Data().write(to: repair)) != nil else { return }
        try? FileManager.default.removeItem(at: root.appending(path: "models"))
    }

    private func start() {
        share = 0
        download = Task {
            do {
                try await fetch { share in Task { await self.report(share) } }
                try Data().write(to: marker)
                try? FileManager.default.removeItem(at: repair)
                end(nil)
            } catch {
                if error as? DomainError == .speechModelNotReady { clearForRepair() }
                end(error)
            }
        }
    }

    private func report(_ latest: Double) {
        share = max(share, min(latest, 1))
        waiting.values.forEach { $0.yield(share) }
    }

    private func end(_ error: (any Error)?) {
        download = nil
        waiting.values.forEach { $0.finish(throwing: error) }
    }
}
