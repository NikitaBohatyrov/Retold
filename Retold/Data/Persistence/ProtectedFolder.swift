import Foundation

/// A folder of private files. They stay encrypted while the device is locked, except one that is open, so a recording
/// goes on with the screen off.
nonisolated struct ProtectedFolder: Sendable {
    let url: URL

    func folder(_ name: String) throws -> URL {
        let folder = url.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUnlessOpen]
        )
        return folder
    }

    func names() throws -> [String] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
        ).map(\.lastPathComponent)
    }

    func write(_ data: Data, to name: String, in folder: String) throws {
        let file = try self.folder(folder).appending(path: name)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    /// The file's data, or nil when there is no such file.
    func read(_ name: String, in folder: String) throws -> Data? {
        let file = url.appending(path: folder).appending(path: name)
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try Data(contentsOf: file)
    }

    func delete(_ name: String) throws {
        let item = url.appending(path: name)
        guard FileManager.default.fileExists(atPath: item.path) else { return }
        try FileManager.default.removeItem(at: item)
    }
}
