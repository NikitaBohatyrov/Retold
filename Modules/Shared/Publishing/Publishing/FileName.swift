import Foundation

/// A file name made from a title, safe in any file system.
nonisolated enum FileName {
    static func make(_ title: String, extension fileExtension: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/\\:?%*|\"<>.").union(.controlCharacters).union(.newlines)
        let name = title.components(separatedBy: forbidden).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return "\(name.isEmpty ? "Book" : String(name.prefix(80))).\(fileExtension)"
    }
}
