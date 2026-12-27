import SwiftUI

/// A repeating indeterminate segment with a stable size; the opening layer owns its lifetime.
public struct AppMovingLine: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let color: Color
  let width: CGFloat
  let height: CGFloat
  let segment: CGFloat
  let duration: Double
  @State private var started = Date()
  public init(color: Color, width: CGFloat, height: CGFloat, segment: CGFloat, duration: Double) {
    self.color = color
    self.width = width
    self.height = height
    self.segment = segment
    self.duration = duration
  }
  public var body: some View {
    TimelineView(.animation(paused: reduceMotion)) { timeline in
      let fraction = reduceMotion ? 0.5 :
        timeline.date.timeIntervalSince(started).truncatingRemainder(dividingBy: duration)
        / duration
      let position = -segment + (1 + segment) * fraction
      Canvas { context, size in
        let start = max(0, position * size.width)
        let end = min(size.width, (position + segment) * size.width)
        context.fill(
          Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2),
          with: .color(color.opacity(0.12)))
        if end > start {
          context.fill(
            Path(
              roundedRect: CGRect(x: start, y: 0, width: end - start, height: size.height),
              cornerRadius: size.height / 2), with: .color(color.opacity(0.55)))
        }
      }
    }.frame(width: width, height: height).clipShape(Capsule()).accessibilityHidden(true)
  }
}
