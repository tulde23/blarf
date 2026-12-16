import CoreGraphics

/// The slider's effect on a funhouse warp. In the middle the face is as it is. To the right the
/// filter does what it's named for, first up to its designed strength (`normal`) and then well past
/// it. To the left it does the opposite, so Big Ears becomes tiny ears.
enum Strength {
    static let normal = 0.75

    /// A warp spot's radius and strength with the slider at `amount`, 0...1. Past the designed
    /// strength the spot also spreads, because strength alone tops out.
    static func tune(radius: CGFloat, strength: CGFloat, amount: Double) -> (radius: CGFloat, strength: CGFloat) {
        guard strength != 0 else { return (radius, 0) }
        let side = CGFloat(amount) * 2 - 1  // -1...1
        let way: CGFloat = (side < 0) == (strength < 0) ? 1 : -1
        let less = min(1, abs(side) * 2)
        let extra = max(0, abs(side) * 2 - 1)
        let size = abs(strength) * less + (way < 0 ? 0.6 : 0.4) * extra
        return (radius * (1 + 0.5 * extra), max(-1.5, min(0.9, way * size)))
    }
}
