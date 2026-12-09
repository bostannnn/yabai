import SwiftUI

/// Reader slider variant (UI plan 8.7): delayed seek on drag release, immediate seek on tap.
/// Geometry and colors are supplied by the owning reader frame, so the kit owns input/drawing.
public struct AppReaderProgressTrack: View {
  let progress: Float
  let reversed: Bool
  let marks: [Float]
  let trackHeight: CGFloat
  let tickSize: CGSize
  let knobSize: CGSize
  let touchHeight: CGFloat
  let track: Color
  let accent: Color
  let container: Color
  let secondary: Color
  let foreground: Color
  let onSelected: ((Float) -> Void)?
  @State private var dragProgress: Float?
  @GestureState private var dragging = false
  public init(
    progress: Float, reversed: Bool, marks: [Float], trackHeight: CGFloat, tickSize: CGSize,
    knobSize: CGSize, touchHeight: CGFloat, track: Color, accent: Color, container: Color,
    secondary: Color, foreground: Color, onSelected: ((Float) -> Void)?
  ) {
    self.progress = progress
    self.reversed = reversed
    self.marks = marks
    self.trackHeight = trackHeight
    self.tickSize = tickSize
    self.knobSize = knobSize
    self.touchHeight = touchHeight
    self.track = track
    self.accent = accent
    self.container = container
    self.secondary = secondary
    self.foreground = foreground
    self.onSelected = onSelected
  }
  public var body: some View {
    GeometryReader { proxy in
      Canvas { context, size in
        let value = CGFloat(min(max(dragProgress ?? progress, 0), 1))
        let visual = reversed ? 1 - value : value
        let start = reversed ? size.width * visual : 0
        let end = reversed ? size.width : size.width * visual
        func draw(_ rect: CGRect, _ radius: CGFloat, _ color: Color) {
          context.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(color))
        }
        draw(
          CGRect(x: 0, y: (size.height - trackHeight) / 2, width: size.width, height: trackHeight),
          trackHeight / 2, track)
        if end > start {
          draw(
            CGRect(
              x: start, y: (size.height - trackHeight) / 2, width: end - start, height: trackHeight),
            trackHeight / 2, accent)
        }
        var seen: Set<Float> = []
        for mark in marks {
          let clamped = min(max(mark, 0), 1)
          let oriented = reversed ? 1 - clamped : clamped
          guard oriented > 0, oriented < 1, seen.insert(oriented).inserted else { continue }
          let x = size.width * CGFloat(oriented)
          draw(
            CGRect(
              x: x - tickSize.width / 2, y: (size.height - tickSize.height) / 2,
              width: tickSize.width, height: tickSize.height), tickSize.width / 2,
            x >= start && x <= end ? container.opacity(0.55) : secondary.opacity(0.7))
        }
        let x = min(
          max(size.width * visual, knobSize.width / 2),
          max(knobSize.width / 2, size.width - knobSize.width / 2))
        draw(
          CGRect(
            x: x - knobSize.width / 2, y: (size.height - knobSize.height) / 2,
            width: knobSize.width, height: knobSize.height), knobSize.width / 2, foreground)
      }.contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0).updating($dragging) { _, flag, _ in flag = true }
            .onChanged { value in
              if onSelected != nil {
                dragProgress = selection(value.location.x, width: proxy.size.width)
              }
            }
            .onEnded { value in
              if let selected = selection(value.location.x, width: proxy.size.width) {
                onSelected?(selected)
              }
              dragProgress = nil
            }, including: onSelected == nil ? .none : .all
        )
        .onChange(of: dragging) { _, value in if !value { dragProgress = nil } }
    }.frame(height: touchHeight).accessibilityLabel("Reading position")
      .accessibilityValue("\(Int(min(max(progress, 0), 1) * 100))%")
      .accessibilityAdjustableAction { direction in
        if direction == .increment { onSelected?(min(progress + 0.01, 1)) }
        if direction == .decrement { onSelected?(max(progress - 0.01, 0)) }
      }
  }
  private func selection(_ x: CGFloat, width: CGFloat) -> Float? {
    guard width > 0 else { return nil }
    let fraction = Float(min(max(x / width, 0), 1))
    return reversed ? 1 - fraction : fraction
  }
}
/// A repeating indeterminate segment with a stable size; the opening layer owns its lifetime.
public struct AppMovingLine: View {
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
    TimelineView(.animation) { timeline in
      let fraction =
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
