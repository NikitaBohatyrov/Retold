import Foundation

/// Turns a raw transcript into the material format the app and the AI work with: paragraphs that open with the time
/// they start at, under the recording's own metadata line.
public enum RecordingMaterial {
    /// A paragraph ends at a pause this long, or at the first sentence end past `longParagraph`.
    private static let pause = 1.6
    private static let longParagraph = 35.0

    public static func markdown(_ recording: Recording) -> String {
        let day = recording.createdAt.formatted(.iso8601.year().month().day())
        let head = "<!-- rec:\(recording.id) recorded:\(day) length:\(Timecode.text(recording.duration)) -->"
        let body = paragraphs(recording.transcript).map { "[\(Timecode.text($0.start))] \($0.text)" }
        return ([head] + body).joined(separator: "\n\n")
    }

    public static func paragraphs(_ lines: [TranscriptLine]) -> [TranscriptLine] {
        var result: [TranscriptLine] = []
        for line in lines {
            let text = line.text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !text.isEmpty else { continue }
            if var last = result.last, !startsParagraph(after: last, at: line.start) {
                last.end = line.end
                last.text += " " + text
                result[result.count - 1] = last
            } else {
                result.append(TranscriptLine(start: line.start, end: line.end, text: text))
            }
        }
        return result
    }

    private static func startsParagraph(after last: TranscriptLine, at start: Double) -> Bool {
        let endsSentence = last.text.last.map { ".!?…".contains($0) } ?? false
        return start - last.end >= pause || (endsSentence && last.end - last.start >= longParagraph)
    }
}
