import SwiftUI

/// How things move, named by what they do. A book is large and heavy, so it never bounces.
public enum Motion {
    public static let openBook = Animation.smooth(duration: 1)
    public static let closeBook = Animation.smooth(duration: 0.6)
    /// The stitch being sewn along a passage.
    public static let sew = Animation.smooth(duration: 0.6)
    /// Things that appear, leave or make room.
    public static let layout = Animation.smooth(duration: 0.38)
}
