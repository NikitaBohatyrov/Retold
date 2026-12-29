import Domain
import Foundation
import OSLog

/// Keeps each recording in a folder of its own: `audio.m4a` and `recording.json`.
public actor LiveRecordingRepository: RecordingRepository {
    private static let log = Logger(subsystem: "com.retold.app", category: "recordings")
    private let files: ProtectedFolder

    public init(root: URL = .documentsDirectory) {
        files = ProtectedFolder(url: root.appending(path: "Recordings", directoryHint: .isDirectory))
    }

    public func recordings() throws -> [Recording] {
        try files.names().compactMap { name in
            do {
                // A folder without its JSON is a recording still being made.
                guard let data = try files.read("recording.json", in: name) else { return nil }
                return try JSONDecoder().decode(Recording.self, from: data)
            } catch {
                Self.log.error("Skipped recording \(name): \(error.localizedDescription)")
                return nil
            }
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ recording: Recording) throws {
        try files.write(JSONEncoder().encode(recording), to: "recording.json", in: recording.id)
    }

    public func delete(_ id: Recording.ID) throws {
        try files.delete(id)
    }

    public func audioURL(for id: Recording.ID) throws -> URL {
        try files.folder(id).appending(path: "audio.m4a")
    }
}
