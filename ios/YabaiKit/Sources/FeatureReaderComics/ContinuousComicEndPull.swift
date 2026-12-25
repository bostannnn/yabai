import CoreGraphics

/// The turn after the last page in Scroll, decided as the finger lifts: a pull that began with the strip
/// already at its end. The one that brings the end up only stretches the strip and lets it back.
struct ContinuousComicEndPull {
  /// How far past its end the strip must be: the stretch follows a finger's 48 at about half.
  static let minStretch: CGFloat = 24
  private var beganAtEnd = false
  mutating func begin(atEnd: Bool) { beganAtEnd = atEnd }
  mutating func end(stretch: CGFloat) -> Bool {
    defer { beganAtEnd = false }
    return beganAtEnd && stretch > Self.minStretch
  }
}
