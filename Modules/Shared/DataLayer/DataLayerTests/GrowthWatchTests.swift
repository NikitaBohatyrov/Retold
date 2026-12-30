import Testing
@testable import DataLayer

struct GrowthWatchTests {
    @Test func aFileThatStandsStillIsNoticed() {
        var watch = GrowthWatch()
        let readings: [(size: UInt64, time: Double)] = [(100, 1), (200, 25), (200, 54), (200, 55)]

        let stalls = readings.map { watch.hasStalled(size: $0.size, at: $0.time) }

        #expect(stalls == [false, false, false, true])
    }

    @Test func aFileThatGrowsInLeapsIsFine() {
        var watch = GrowthWatch()
        let stalls = (0...600).filter { second in
            watch.hasStalled(size: UInt64(second / 20) * 160_000, at: Double(second))
        }
        #expect(stalls.isEmpty)
    }
}
