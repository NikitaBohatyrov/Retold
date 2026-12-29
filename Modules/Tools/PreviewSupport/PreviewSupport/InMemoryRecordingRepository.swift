import Domain
import Foundation

#if DEBUG
/// Keeps recordings in memory only.
public actor InMemoryRecordingRepository: RecordingRepository {
    private var kept: [Recording]

    public init(_ recordings: [Recording] = []) {
        kept = recordings
    }

    public func recordings() -> [Recording] {
        kept.sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ recording: Recording) {
        kept.removeAll { $0.id == recording.id }
        kept.append(recording)
    }

    public func delete(_ id: Recording.ID) {
        kept.removeAll { $0.id == id }
    }

    public func audioURL(for id: Recording.ID) -> URL {
        .temporaryDirectory.appending(path: "\(id).m4a")
    }
}
#endif
