import Foundation

enum FreeSpace {
    /// The bytes that can still be written to the disk `folder` is on, or nil when the system can't say.
    static func bytes(at folder: URL) -> Int64? {
        let values = try? folder.resourceValues(
            forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]
        )
        // The first counts what iOS would clear away. It is also 0 when the system doesn't know.
        if let bytes = values?.volumeAvailableCapacityForImportantUsage, bytes > 0 { return bytes }
        return values?.volumeAvailableCapacity.map(Int64.init)
    }
}
