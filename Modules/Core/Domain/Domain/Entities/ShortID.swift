import Foundation

/// Makes the short, permanent ids that recordings, acts and passages carry in the manuscript, such as `p-7f3a2c`.
///
/// They are short because the AI reads and repeats them, and random because text and order both change.
public enum ShortID {
    public static func make(_ prefix: String) -> String {
        let alphabet = Array("abcdefghjkmnpqrstuvwxyz23456789")
        let code = (0..<6).compactMap { _ in alphabet.randomElement() }
        return "\(prefix)-\(String(code))"
    }
}
