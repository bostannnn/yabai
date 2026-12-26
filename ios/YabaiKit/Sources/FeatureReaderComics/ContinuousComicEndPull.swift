import CoreGraphics
import FeatureReaderCore

/// Observe the finger without consuming the strip's pan. Stretch can belong to a previous flick.
struct ContinuousComicEndPull {
  private var start: ReaderPointerSample?
  private var eligible = false

  mutating func receive(_ samples: [ReaderPointerSample], atEnd: Bool, stretch: CGFloat) -> Bool {
    guard let first = samples.first else { return false }
    if start == nil {
      guard first.pressed else { return false }
      start = first
      eligible = atEnd
    }
    guard let start else { return false }
    if samples.count > 1 || first.id != start.id { eligible = false }
    guard !samples.contains(where: \.pressed) else { return false }
    defer { self.start = nil }
    let drag = first.position - start.position
    return eligible && atEnd && stretch > 24
      && -drag.y > TerminalSwipeMinDistance && -drag.y >= abs(drag.x) * 1.2
  }
}
