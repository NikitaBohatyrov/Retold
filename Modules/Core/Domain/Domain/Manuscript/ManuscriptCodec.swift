import Foundation

/// Writes a book as Markdown and reads it back. This is the file on disk and the text the AI reads.
///
/// What only the app and the AI need sits in HTML comments, which no Markdown reader shows:
///
///     <!-- act:a-k2m9xp -->
///     ## The workshop
///
///     <!-- p:p-7f3a2c rec:r-04kd8s t:04:12-05:30 when:2003-summer -->
///     Grandfather's workshop always smelled of pine.
///
/// A passage told in several recordings lists them, and their times in the same order:
///
///     <!-- p:p-7f3a2c rec:r-04kd8s,r-9w3hne t:04:12-05:30,00:10-01:20 -->
///
/// One the person had written or changed in the chat says so, and may have no recording behind it:
///
///     <!-- p:p-7f3a2c chat:yes -->
///
/// The book's own line also lists what the person had taken out again (`out` and `outt`).
///
/// What the person asked of every later writing stands before the first act, each under `<!-- rule -->`.
public enum ManuscriptCodec {
    public static func markdown(_ book: Book) -> String {
        var blocks = [
            comment([
                ("book", book.id), ("tone", book.tone.rawValue), ("cover", book.cover.rawValue),
                ("created", String(Int(book.createdAt.timeIntervalSince1970))),
                ("recs", list(book.recordingIDs)),
                ("out", list(book.leftOut.map(\.recordingID))), ("outt", times(book.leftOut)),
            ]) + "\n# \(oneLine(book.title))",
        ]
        if !book.author.isEmpty {
            blocks.append("<!-- author -->\n\(oneLine(book.author))")
        }
        blocks += book.rules.map { "<!-- rule -->\n\(oneLine($0))" }
        for act in book.acts {
            blocks.append(comment([("act", act.id)]) + "\n## \(oneLine(act.title))")
            blocks.append(contentsOf: act.passages.map(markdown))
        }
        return blocks.joined(separator: "\n\n") + "\n"
    }

    public static func markdown(_ passage: Passage) -> String {
        comment([
            ("p", passage.id), ("rec", list(passage.sources.map(\.recordingID))), ("t", times(passage.sources)),
            ("when", passage.when.map(token)), ("chat", passage.isFromChat ? "yes" : nil),
        ]) + "\n" + escaped(passage.text)
    }

    public static func book(from markdown: String) throws(ManuscriptError) -> Book {
        var book: Book?
        var section = Section.none
        var body: [String] = []

        func close() {
            let text = unescaped(body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
            body = []
            guard var open = book else { return }
            switch section {
            case .none: return
            case .book: open.title = heading(text)
            case .author: open.author = text
            case .rule: open.rules.append(text)
            case .act(let id): open.acts.append(Act(id: id, title: heading(text)))
            case .passage(var passage):
                passage.text = text
                if open.acts.isEmpty { open.acts.append(Act(title: "")) }
                open.acts[open.acts.count - 1].passages.append(passage)
            }
            book = open
        }

        for line in markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            guard let fields = fields(of: line) else {
                body.append(line)
                continue
            }
            close()
            if let id = fields["book"] {
                book = Book(
                    id: id, title: "", tone: fields["tone"].flatMap(Tone.init) ?? .warm,
                    cover: fields["cover"].flatMap(CoverStyle.init) ?? .oxblood,
                    createdAt: fields["created"].flatMap(Double.init).map(Date.init(timeIntervalSince1970:)) ?? .now,
                    recordingIDs: fields["recs"]?.split(separator: ",").map(String.init) ?? [],
                    leftOut: sources(fields["out"], fields["outt"])
                )
                section = .book
            } else if fields["author"] != nil {
                section = .author
            } else if fields["rule"] != nil {
                section = .rule
            } else if let id = fields["act"] {
                section = .act(id)
            } else if let id = fields["p"] {
                var passage = Passage(id: id, when: fields["when"], text: "", isFromChat: fields["chat"] != nil)
                passage.sources = sources(fields["rec"], fields["t"])
                section = .passage(passage)
            }
        }
        close()
        guard let book else { throw .notAManuscript }
        return book
    }

    private enum Section {
        case none, book, author, rule, act(String), passage(Passage)
    }

    private static func comment(_ fields: [(String, String?)]) -> String {
        "<!-- " + fields.compactMap { key, value in value.map { "\(key):\($0)" } }.joined(separator: " ") + " -->"
    }

    /// The fields of a metadata line, or nil for a line of text. A field without a value reads as an empty one.
    private static func fields(of line: String) -> [String: String]? {
        guard line.hasPrefix("<!-- "), line.hasSuffix(" -->") else { return nil }
        let pairs = line.dropFirst(5).dropLast(4).split(separator: " ").compactMap { field in
            let parts = field.split(separator: ":", maxSplits: 1)
            return parts.first.map { (String($0), parts.count > 1 ? String(parts[1]) : "") }
        }
        return Dictionary(pairs) { first, _ in first }
    }

    private static func times(_ sources: [Passage.Source]) -> String? {
        list(sources.map { "\(Timecode.text($0.start))-\(Timecode.text($0.end))" })
    }

    private static func sources(_ recordings: String?, _ times: String?) -> [Passage.Source] {
        let recordings = recordings?.split(separator: ",").map(String.init) ?? []
        let times = times?.split(separator: ",") ?? []
        return zip(recordings, times).compactMap { recording, time in
            let ends = time.split(separator: "-").compactMap { Timecode.seconds(String($0)) }
            guard ends.count == 2 else { return nil }
            return Passage.Source(recordingID: recording, start: ends[0], end: ends[1])
        }
    }

    private static func list(_ values: [String]) -> String? {
        values.isEmpty ? nil : values.joined(separator: ",")
    }

    private static func heading(_ text: String) -> String {
        String(text.drop { $0 == "#" }).trimmingCharacters(in: .whitespaces)
    }

    private static func oneLine(_ text: String) -> String {
        escaped(text.split(whereSeparator: \.isNewline).joined(separator: " "))
    }

    /// A value inside a comment holds no space and cannot end the comment.
    private static func token(_ text: String) -> String {
        text.split { $0.isWhitespace || $0 == ">" || $0 == "<" }.joined(separator: "-")
    }

    /// Told words can hold anything. A comment typed into a passage must not read as the book's own metadata, so it
    /// gets a backslash, and one that has backslashes already gets one more.
    private static func escaped(_ text: String) -> String {
        text.replacing(/<(\\*)!--/) { "<\\\($0.1)!--" }
    }

    private static func unescaped(_ text: String) -> String {
        text.replacing(/<\\(\\*)!--/) { "<\($0.1)!--" }
    }
}

public enum ManuscriptError: Error, Equatable {
    case notAManuscript
}
