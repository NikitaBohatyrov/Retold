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

    private func start() {
        share = 0
        download = Task {
            do {
                try await fetch { share in Task { await self.report(share) } }
                try Data().write(to: marker)
                end(nil)
            } catch {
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
