import SwiftUI

/// A voice drawn as one stitched thread, the mark of a told moment across the app.
public struct VoiceThread: View {
    private let levels: [Double]

    public init(levels: [Double]) {
        self.levels = levels
    }

    public var body: some View {
        Canvas { context, size in
            let step = size.width / 60
            let offset = size.width - Double(levels.count) * step
            for (index, level) in levels.enumerated() {
                let height = max(3, level * size.height)
                let x = offset + (Double(index) + 0.5) * step
                var stitch = Path()
                stitch.move(to: CGPoint(x: x, y: (size.height - height) / 2))
                stitch.addLine(to: CGPoint(x: x, y: (size.height + height) / 2))
                context.stroke(stitch, with: .color(.thread), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
    }
}
