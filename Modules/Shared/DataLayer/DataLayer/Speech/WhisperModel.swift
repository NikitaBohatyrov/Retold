import Domain
import Foundation
import WhisperKit

/// Keeps the Whisper model on this device. Everyone who needs it waits for the same download.
public actor WhisperModel {
    /// Whisper "small", compressed: 217 MB instead of 486.
    public static let compressedSmall = "openai_whisper-small_216MB"
    static let megabytes = 217

    private let root: URL
    private let variant: String
    private var download: Task<URL, any Error>?

    public init(
        root: URL = .applicationSupportDirectory.appending(path: "Whisper"), variant: String = compressedSmall
    ) {
        self.root = root
        self.variant = variant
    }

    var isReady: Bool { FileManager.default.fileExists(atPath: marker.path(percentEncoded: false)) }

    /// The folder of the model, once it is there. The download goes on when the caller stops waiting.
    func folder(onProgress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> URL {
        if isReady { return folder }
        let task = download ?? Task { [root, variant, folder, marker] in
            try await Self.fetch(variant, into: root, folder: folder, marker: marker, onProgress: onProgress)
        }
        download = task
        defer { download = nil }
        return try await task.value
    }

    /// Loads the model for one job. It is not kept: it takes a few hundred megabytes, and no two jobs may share it.
    nonisolated func load(from folder: URL) async throws -> sending WhisperKit {
        try await Self.load(from: folder, root: root)
    }

    private var folder: URL { root.appending(path: "models/argmaxinc/whisperkit-coreml/\(variant)") }
    /// Written last, so a download that was cut short is not taken for a model.
    private var marker: URL { root.appending(path: "\(variant).ready") }

    @concurrent
    private static func fetch(
        _ variant: String, into root: URL, folder: URL, marker: URL, onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        do {
            var root = root
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            // It can be downloaded again, so it has no place in the reader's backup.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try root.setResourceValues(values)
            _ = try await WhisperKit.download(variant: variant, downloadBase: root) {
                onProgress($0.fractionCompleted)
            }
            // The first load is slow, because the model is fitted to this chip. It also fetches the vocabulary.
            _ = try await load(from: folder, root: root)
            try Data().write(to: marker)
            return folder
        } catch {
            throw DomainError.speechModelMissing
        }
    }

    @concurrent
    private static func load(from folder: URL, root: URL) async throws -> sending WhisperKit {
        try await WhisperKit(WhisperKitConfig(
            modelFolder: folder.path(percentEncoded: false), tokenizerFolder: root, verbose: false, logLevel: .error,
            prewarm: true, load: true, download: false
        ))
    }
}
