import Foundation

/// What a recording is about, so its teller can recognise it weeks later without listening again.
nonisolated struct RecordingDigest: Codable, Hashable, Sendable {
    struct Moment: Codable, Hashable, Sendable {
        var time: Double
        var label: String
    }

    var title: String
    var summary: String
    var people: [String] = []
    var places: [String] = []
    var moments: [Moment] = []
}
