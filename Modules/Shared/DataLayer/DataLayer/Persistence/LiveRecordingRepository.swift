import AVFoundation
import Domain
import Foundation
import OSLog

/// Keeps each recording in a folder of its own: `audio.aac` and `recording.json`.
///
/// The sound is a plain stream of AAC packets, each readable without the others. When the app is closed in the middle
/// of a story, everything told until then can still be played. An `.m4a` gets its index only at the end, and without
/// it nothing can. A story that was paused has a file per part, which are joined when the sound is asked for.
public actor LiveRecordingRepository: RecordingRepository {
    private static let log = Logger(subsystem: "com.retold.app", category: "recordings")
    private static let details = "recording.json"
    private static let sound = "audio.aac"
    /// What earlier versions recorded.
    private static let earlierSound = "audio.m4a"

    private let files: ProtectedFolder

    public init(root: URL = .documentsDirectory) {
        files = ProtectedFolder(url: root.appending(path: "Recordings", directoryHint: .isDirectory))
    }

    public func recordings() throws -> [Recording] {
        files.emptyTrash()
        return try files.names().compactMap(recording).sorted { $0.createdAt > $1.createdAt }
    }

    public func create(_ recording: Recording) throws -> URL {
        try files.write(JSONEncoder().encode(recording), to: Self.details, in: recording.id)
        return try files.folder(recording.id).appending(path: Self.sound)
    }

    public func save(_ recording: Recording) throws {
        guard files.exists(recording.id) else { throw DomainError.notFound }
        try files.write(JSONEncoder().encode(recording), to: Self.details, in: recording.id)
    }

    public func delete(_ id: Recording.ID) throws {
        try files.delete(id)
    }

    public func audioURL(for id: Recording.ID) throws -> URL {
        guard let url = sound(of: id) else { throw DomainError.notFound }
        try SoundParts.join(into: url)
        return url
    }

    public func canOpenSound(of id: Recording.ID) -> Bool {
        guard let url = sound(of: id), let file = try? FileHandle(forReadingFrom: url) else { return false }
        try? file.close()
        return true
    }

    public func soundLength(of id: Recording.ID) -> Double? {
        guard let url = sound(of: id) else { return nil }
        // Without room to join them, the parts are measured one by one.
        try? SoundParts.join(into: url)
        // A story without sound is deleted, so only what is known to be empty counts as that.
        guard let parts = try? SoundParts.parts(of: url).map(\.url) else { return 0 }
        if SoundParts.size(of: url) == 0, parts.isEmpty { return nil }
        return ([url] + parts).map(Self.seconds).reduce(0, +)
    }

    private static func seconds(in file: URL) -> Double {
        guard let sound = try? AVAudioFile(forReading: file) else { return 0 }
        return Double(sound.length) / sound.fileFormat.sampleRate
    }

    private func sound(of id: Recording.ID) -> URL? {
        [Self.sound, Self.earlierSound].first { files.exists("\(id)/\($0)") }
            .map { files.url.appending(path: id).appending(path: $0) }
    }

    private func recording(in folder: String) -> Recording? {
        do {
            if let data = try files.read(Self.details, in: folder) {
                return try JSONDecoder().decode(Recording.self, from: data)
            }
        } catch is DecodingError {
            Self.log.error("The details of recording \(folder) can't be read")
        } catch {
            // The file may be fine and only locked now, so nothing may be made up in its place.
            Self.log.error("Skipped recording \(folder): \(error.localizedDescription)")
            return nil
        }
        return recordingWithoutDetails(in: folder)
    }

    /// A story whose details are lost still has its sound, and the teller gets it back as one that was cut short.
    private func recordingWithoutDetails(in folder: String) -> Recording? {
        guard let url = sound(of: folder) else { return nil }
        let created = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate
        var recording = Recording(id: folder, createdAt: created ?? .now, duration: 0)
        recording.stage = .recording
        return recording
    }
}
