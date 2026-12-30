import Foundation

/// The parts of one story's sound. Every pause ends a part, because a recorder that was stopped, also by a phone call,
/// would write over its file if it went on.
///
/// A part is named after the byte of the whole sound it starts at. Joining can then be cut short anywhere and done
/// again: what a part adds always goes to the same place. AAC packets need no change to follow each other.
enum SoundParts {
    private static let prefix = "part-"
    private static let piece = 1 << 20

    /// Where the sound that follows `sound` and its parts so far is to be written.
    static func next(after sound: URL) throws -> URL {
        guard let size = size(of: sound), size > 0 else { return sound }
        let parts = try parts(of: sound)
        let start = parts.last.map { $0.start + (Self.size(of: $0.url) ?? 0) } ?? size
        return sound.deletingLastPathComponent().appending(path: "\(prefix)\(start).aac")
    }

    /// Moves every part to the end of `sound`. When there is no room for one, it stays as it is.
    static func join(into sound: URL) throws {
        for part in try parts(of: sound) {
            let whole = try FileHandle(forWritingTo: sound)
            defer { try? whole.close() }
            let added = try FileHandle(forReadingFrom: part.url)
            defer { try? added.close() }
            // A sound that lost its end in a crash is shorter than the part expects. Filling the gap would damage both.
            let start = min(part.start, try whole.seekToEnd())
            try whole.truncate(atOffset: start)
            do {
                while let bytes = try added.read(upToCount: piece), !bytes.isEmpty {
                    try whole.write(contentsOf: bytes)
                }
                try whole.synchronize()
            } catch {
                // Half a copy would only take the last free space from everything else.
                try? whole.truncate(atOffset: start)
                throw error
            }
            try FileManager.default.removeItem(at: part.url)
        }
    }

    /// Makes sure that what was written survives a crash of the whole device.
    static func synchronize(_ file: URL) {
        guard let handle = try? FileHandle(forWritingTo: file) else { return }
        try? handle.synchronize()
        try? handle.close()
    }

    /// The bytes in a file right now, or nil when there is no such file.
    static func size(of file: URL) -> UInt64? {
        // A URL remembers its size, and this one grows.
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
        return attributes?[.size] as? UInt64
    }

    /// The parts that are not joined yet, in the order they were told.
    static func parts(of sound: URL) throws -> [(start: UInt64, url: URL)] {
        try FileManager.default.contentsOfDirectory(
            at: sound.deletingLastPathComponent(), includingPropertiesForKeys: nil
        )
        .compactMap { url in
            let name = url.deletingPathExtension().lastPathComponent
            guard name.hasPrefix(prefix) else { return nil }
            return UInt64(name.dropFirst(prefix.count)).map { ($0, url) }
        }
        .sorted { $0.start < $1.start }
    }
}
