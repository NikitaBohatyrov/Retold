import Foundation

nonisolated extension Double {
    /// Seconds as a clock shows them, such as `4:12`.
    public var clock: String {
        Duration.seconds(self).formatted(.time(pattern: self >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }

    /// Seconds in words, such as `4 min, 12 sec`, which VoiceOver reads well.
    public var spokenDuration: String {
        Duration.seconds(self).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}
