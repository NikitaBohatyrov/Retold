import Foundation
import Testing
@testable import BooksFeature

struct ReadingPlacesTests {
    @Test func aBookOpensWhereItWasLeft() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let places = ReadingPlaces(defaults: defaults)

        places["b"].turned(to: BookPlace(passage: "p", character: 120))
        places["b"].turned(to: nil)

        #expect(ReadingPlaces(defaults: defaults)["b"].place == BookPlace(passage: "p", character: 120))
        #expect(places["b"] === places["b"])
        #expect(places["other"].place == nil)
    }
}
