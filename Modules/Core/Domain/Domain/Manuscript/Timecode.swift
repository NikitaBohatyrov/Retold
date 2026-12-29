import Foundation

/// Seconds as the manuscript writes them: `04:12`, or `1:04:12` past an hour.
public enum Timecode {
    public static func text(_ seconds: Double) -> String {
        let total = Int(max(0, seconds.rounded()))
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        let tail = "\(padded(minutes)):\(padded(rest))"
        return hours > 0 ? "\(hours):\(tail)" : tail
    }

    public static func seconds(_ text: String) -> Double? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard (2...3).contains(parts.count), !parts.contains(nil) else { return nil }
        let numbers = parts.compactMap(\.self)
        guard numbers.allSatisfy({ $0 >= 0 }), numbers.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
        return Double(numbers.reduce(0) { $0 * 60 + $1 })
    }

    private static func padded(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}
