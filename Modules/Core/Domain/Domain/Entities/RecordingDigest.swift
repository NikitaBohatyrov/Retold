import Foundation

/// What a recording is about, so its teller can recognise it weeks later without listening again.
public struct RecordingDigest: Codable, Hashable, Sendable {
    public struct Moment: Codable, Hashable, Sendable {
        public var time: Double
        public var label: String

        public init(time: Double, label: String) {
            self.time = time
            self.label = label
        }
    }

    public var title: String
    public var summary: String
    public var people: [String]
    public var places: [String]
    public var moments: [Moment]

    public init(
        title: String, summary: String, people: [String] = [], places: [String] = [], moments: [Moment] = []
    ) {
        self.title = title
        self.summary = summary
        self.people = people
        self.places = places
        self.moments = moments
    }
}
