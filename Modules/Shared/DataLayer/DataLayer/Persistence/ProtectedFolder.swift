import Foundation

/// A folder of private files. They stay encrypted while the device is locked, except one that is open, so a recording
/// goes on with the screen off.
struct ProtectedFolder: Sendable {
    let url: URL

    /// Where things go on their way out. It is hidden, so nothing in it is listed.
    private var trash: URL { url.appending(path: ".trash", directoryHint: .isDirectory) }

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

    /// Moves the item out of sight in one step, then removes it. A folder that was removed file by file could be cut
    /// short halfway, and what was left of it would look like something to recover.
    func delete(_ name: String) throws {
        guard exists(name) else { return }
        let item = url.appending(path: name)
        do {
            try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: item, to: trash.appending(path: UUID().uuidString))
        } catch {
            // A full disk may have no room for the trash, and deleting is how the reader makes some.
            return try FileManager.default.removeItem(at: item)
        }
        emptyTrash()
    }

    /// Frees the space of what was deleted. What can't be removed now is removed the next time.
    func emptyTrash() {
        try? FileManager.default.removeItem(at: trash)
    }
}
