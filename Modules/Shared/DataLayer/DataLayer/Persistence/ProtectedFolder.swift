import Foundation

/// A folder of private files. They stay encrypted while the device is locked, except one that is open, so a recording
/// goes on with the screen off.
struct ProtectedFolder: Sendable {
    let url: URL

    /// What the names of deleted items start with until they are removed. It hides them, so none of them is listed.
    private static let deleted = ".deleted-"

    /// Makes the folder when it isn't there yet.
    func folder(_ name: String) throws -> URL {
        let folder = url.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUnlessOpen]
        )
        return folder
    }

    func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: url.appending(path: name).path(percentEncoded: false))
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

    /// Hides the item in one step, then removes it. A folder that was removed file by file could be cut short halfway,
    /// and what was left of it would look like something to recover.
    func delete(_ name: String) throws {
        guard exists(name) else { return }
        let hidden = url.appending(path: Self.deleted + UUID().uuidString)
        try FileManager.default.moveItem(at: url.appending(path: name), to: hidden)
        emptyTrash()
    }

    /// Frees the space of what was deleted. What can't be removed now is removed the next time.
    func emptyTrash() {
        let items = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
        for item in items ?? [] where item.lastPathComponent.hasPrefix(Self.deleted) {
            try? FileManager.default.removeItem(at: item)
        }
    }
}
