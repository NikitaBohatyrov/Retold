import CoreGraphics

/// Spacing tokens on a 4-pt grid. Feature views use these instead of raw numbers, so a
/// spacing change is one edit. Add colors, typography and shared components next to it.
public nonisolated enum Spacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let s: CGFloat = 12
    public static let m: CGFloat = 16
    public static let l: CGFloat = 24
    public static let xl: CGFloat = 32
}
