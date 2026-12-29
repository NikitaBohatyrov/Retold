import Foundation

enum FreeSpace {
    /// The bytes that can still be written to the disk `folder` is on, or nil when the system can't say.
    static func bytes(at folder: URL) -> Int64? {
        let values = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return values?.volumeAvailableCapacityForImportantUsage.flatMap { $0 > 0 ? $0 : nil }
    }
}
