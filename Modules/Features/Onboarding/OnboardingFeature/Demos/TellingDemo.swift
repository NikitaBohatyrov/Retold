import DesignSystem
import SwiftUI

/// A voice, and its words appearing as they are said.
struct TellingDemo: View {
    let isActive: Bool
    @State private var heard = 0
    @State private var levels: [Double] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let words = SampleTelling.spoken.split(separator: " ")

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            VoiceThread(levels: levels).frame(height: 96)
            // The whole text keeps the lines from jumping while the words come in.
            Text("\(said) \(Text(verbatim: unsaid).foregroundStyle(.clear))")
                .font(.system(.title3, design: .serif))
        }
        .frame(maxHeight: .infinity)
        .accessibilityElement()
        .accessibilityLabel(SampleTelling.spoken)
        .task(id: isActive) {
            guard isActive else { return }
            await tell()
        }
    }

    private var said: String { words.prefix(heard).joined(separator: " ") }
    private var unsaid: String { words.dropFirst(heard).joined(separator: " ") }

    private func tell() async {
        guard !reduceMotion else {
            heard = words.count
            levels = (0..<60).map(Self.level)
            return
        }
        heard = 0
        levels = []
        for tick in 0..<(words.count * 3) {
            guard (try? await Task.sleep(for: .milliseconds(90))) != nil else { return }
            levels = (levels + [Self.level(tick)]).suffix(60)
            heard = (tick + 1) / 3
        }
    }

    /// Something like speech: words that rise and fall, with a breath now and then.
    private static func level(_ tick: Int) -> Double {
        let position = Double(tick)
        return tick % 17 > 14 ? 0.05 : 0.2 + 0.6 * abs(sin(position * 0.9) * cos(position * 0.37))
    }
}
