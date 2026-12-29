import CoreML
import Domain
import Foundation
import WhisperKit

/// Fetches a Whisper model and fits it to this device's chip.
struct WhisperDownload: Sendable {
    /// Free space the 217 MB model needs while it is downloaded and fitted, when it is there twice for a while.
    private static let neededBytes: Int64 = 600_000_000

    let root: URL
    let variant: String

    static func folder(of variant: String, in root: URL) -> URL {
        root.appending(path: "models/argmaxinc/whisperkit-coreml/\(variant)")
    }

    /// Each step fails for its own reasons, and only a missing connection is worth going online for.
    @concurrent
    func callAsFunction(onProgress: @escaping @Sendable (Double) -> Void) async throws {
        do {
            try prepareRoot()
            _ = try await WhisperKit.download(variant: variant, downloadBase: root) {
                onProgress($0.fractionCompleted)
            }
            onProgress(1)
        } catch let error as CancellationError {
            throw error
        } catch {
            throw DomainError(error, otherwise: .speechModelMissing)
        }
        do {
            // The first load can take a minute, because the model is fitted to this chip. Done here, the first story
            // doesn't wait for it. It also fetches the vocabulary.
            _ = try await Self.load(from: Self.folder(of: variant, in: root), root: root)
        } catch let error as CancellationError {
            throw error
        } catch {
            let failure = Self.explained(error)
            // The files are all there and still no model. One of them is damaged, and a download keeps files it has.
            if failure == .speechModelNotReady {
                try? FileManager.default.removeItem(at: root.appending(path: "models"))
            }
            throw failure
        }
    }

    @concurrent
    static func load(from folder: URL, root: URL) async throws -> sending WhisperKit {
        try await WhisperKit(WhisperKitConfig(
            modelFolder: folder.path(percentEncoded: false), tokenizerFolder: root, verbose: false, logLevel: .error,
            prewarm: true, load: true, download: false
        ))
    }

    private func prepareRoot() throws {
        var root = root
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        // It can be downloaded again, so it has no place in the reader's backup.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try root.setResourceValues(values)
        // Checked first, because a full disk halfway comes back as a failed download.
        if let free = FreeSpace.bytes(at: root), free < Self.neededBytes { throw DomainError.diskFull }
    }

    /// Loading also goes online for the vocabulary, so not every failure to load is the model's. None of them is the
    /// fault of the recording that waits for it.
    static func explained(_ error: any Error) -> DomainError {
        let isAboutTheModel = error is WhisperError || (error as NSError).domain == MLModelErrorDomain
        return DomainError(error, otherwise: isAboutTheModel ? .speechModelNotReady : .speechModelMissing)
    }
}
