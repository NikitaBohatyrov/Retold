import DesignSystem
import SwiftUI

/// The thread in the margin that ties a passage to the voice that told it. It is sewn all the way while it plays.
struct Stitch: View {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: 2, y: 4))
                path.addLine(to: CGPoint(x: 2, y: max(5, proxy.size.height - 4)))
            }
            .trim(from: 0, to: isActive ? 1 : min(1, 22 / max(22, proxy.size.height)))
            .stroke(Color.thread, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [7, 6]))
            .animation(reduceMotion ? nil : .smooth(duration: 0.6), value: isActive)
        }
        .frame(width: 4)
        .accessibilityHidden(true)
    }
}
