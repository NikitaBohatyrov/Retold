import Foundation
import WhisperKit

/// The languages Whisper writes down. It doesn't tell regions apart, so "en-US" and "en-GB" are both its "en".
enum WhisperLanguage {
    /// Whisper's own codes, without Cantonese: only the large model knows it, and the others would write English.
    private static let codes = Set(Constants.languages.values).subtracting(["yue"])
    /// Where Whisper kept a code that the rest of the world has replaced.
    private static let replaced = ["nb": "no", "fil": "tl", "jv": "jw"]

    /// The languages as BCP 47 tags, the way they are offered and kept with a recording.
    static let tags = codes.map { code in replaced.first { $0.value == code }?.key ?? code }.sorted()

    /// Whisper's own code for a language, such as "ru" for "ru-RU".
    static func code(of language: String) -> String? {
        guard let tag = Locale(identifier: language).language.languageCode?.identifier(.alpha2) else { return nil }
        let code = replaced[tag] ?? tag
        return codes.contains(code) ? code : nil
    }
}
