import Foundation

public enum ReaderPanAxis: Hashable, Sendable { case Horizontal, Vertical }
public enum ReaderZoomGestureMode: Hashable, Sendable {
  case Undecided, Yielded, Pan, Transform
  public var isActive: Bool { self == .Pan || self == .Transform }
}
public struct ReaderPointerSample: Hashable, Sendable {
  public var id: Int
  public var position: ReaderOffset
  public var pressed: Bool
  public var timeMillis: Int64
  public var consumed: Bool
  public init(
    id: Int, position: ReaderOffset, pressed: Bool, timeMillis: Int64, consumed: Bool = false
  ) {
    self.id = id
    self.position = position
    self.pressed = pressed
    self.timeMillis = timeMillis
    self.consumed = consumed
  }
}
/// Least-squares linear velocity over the last 100 ms. Samples at the same timestamp replace
/// each other (pointer-count transitions may add the same sample twice). Units: points/second.
public struct ReaderPointerVelocity: Sendable {
  private var samples: [ReaderPointerSample] = []
  public init() {}
  public mutating func reset() { samples.removeAll(keepingCapacity: true) }
  public mutating func add(_ sample: ReaderPointerSample) {
    samples.removeAll {
      sample.timeMillis - $0.timeMillis > 100 || $0.timeMillis == sample.timeMillis
    }
    samples.append(sample)
  }
  public func velocity(maximum: Float = 8000, minimum: Float = 0) -> ReaderOffset {
    guard samples.count > 1, let last = samples.last else { return .zero }
    let count = Double(samples.count)
    let meanTime =
      samples.reduce(0.0) { $0 + Double($1.timeMillis - last.timeMillis) / 1000 } / count
    let meanX = samples.reduce(0.0) { $0 + Double($1.position.x) } / count
    let meanY = samples.reduce(0.0) { $0 + Double($1.position.y) } / count
    var denominator = 0.0
    var numeratorX = 0.0
    var numeratorY = 0.0
    for sample in samples {
      let t = Double(sample.timeMillis - last.timeMillis) / 1000 - meanTime
      denominator += t * t
      numeratorX += (Double(sample.position.x) - meanX) * t
      numeratorY += (Double(sample.position.y) - meanY) * t
    }
    guard denominator > 0 else { return .zero }
    func axis(_ value: Double) -> Float {
      let bounded = min(max(Float(value / denominator), -maximum), maximum)
      return abs(bounded) >= minimum ? bounded : 0
    }
    return .init(x: axis(numeratorX), y: axis(numeratorY))
  }
}
/// Compose's Main-pass recognizer over complete pointer snapshots, including released pointers.
/// Return true when the position changes should be consumed. A yielded gesture never reclaims input.
@MainActor public final class ReaderZoomGestureMachine {
  public private(set) var mode = ReaderZoomGestureMode.Undecided
  private var previous: [ReaderPointerSample] = []
  private var accumulatedZoom: Float = 1
  private var accumulatedPan = ReaderOffset.zero
  private var previousCount = 1
  private var lastActiveCount = 1
  private var panAxis = ReaderPanAxis.Horizontal
  private var velocity = ReaderPointerVelocity()
  public var viewportCenter: () -> ReaderOffset
  public var canPan: (ReaderOffset) -> Bool
  public var onPointerDown: () -> Void
  public var onTransformStart: () -> Void
  public var onPan: (ReaderOffset) -> ReaderOffset
  public var onPanRemainder: (ReaderPanAxis, ReaderOffset, ReaderOffset) -> Void
  public var onTransform: (ReaderOffset, ReaderOffset, Float) -> Void
  public var onTransformEnd: (ReaderOffset, ReaderPanAxis?) -> Void
  public init(
    viewportCenter: @escaping () -> ReaderOffset, canPan: @escaping (ReaderOffset) -> Bool,
    onPointerDown: @escaping () -> Void, onTransformStart: @escaping () -> Void,
    onPan: @escaping (ReaderOffset) -> ReaderOffset,
    onPanRemainder: @escaping (ReaderPanAxis, ReaderOffset, ReaderOffset) -> Void = { _, _, _ in },
    onTransform: @escaping (ReaderOffset, ReaderOffset, Float) -> Void,
    onTransformEnd: @escaping (ReaderOffset, ReaderPanAxis?) -> Void
  ) {
    self.viewportCenter = viewportCenter
    self.canPan = canPan
    self.onPointerDown = onPointerDown
    self.onTransformStart = onTransformStart
    self.onPan = onPan
    self.onPanRemainder = onPanRemainder
    self.onTransform = onTransform
    self.onTransformEnd = onTransformEnd
  }
  public func cancel() {
    previous = []
    velocity.reset()
    mode = .Undecided
  }
  @discardableResult public func receive(_ samples: [ReaderPointerSample]) -> Bool {
    if previous.isEmpty {
      guard let first = samples.first(where: { $0.pressed }) else { return false }
      mode = .Undecided
      accumulatedZoom = 1
      accumulatedPan = .zero
      panAxis = .Horizontal
      previousCount = 1
      lastActiveCount = 1
      velocity.reset()
      velocity.add(first)
      previous = samples
      onPointerDown()
      return false
    }
    let pressed = samples.filter(\.pressed)
    let count = pressed.count
    if count > 0 && count != previousCount {
      velocity.reset()
      if let first = pressed.first { velocity.add(first) }
      accumulatedZoom = 1
      accumulatedPan = .zero
    }
    if count > 0 {
      previousCount = count
      lastActiveCount = count
    }
    // Compose centroid/zoom use only pointers down both before and after the event.
    let pairs = pressed.compactMap { current -> (ReaderOffset, ReaderOffset)? in
      guard let old = previous.first(where: { $0.id == current.id && $0.pressed }) else {
        return nil
      }
      return (old.position, current.position)
    }
    let n = Float(pairs.count)
    let oldCenter =
      n > 0 ? pairs.reduce(.zero) { $0 + $1.0 } * (1 / n) : ReaderOffset(x: .nan, y: .nan)
    let newCenter = n > 0 ? pairs.reduce(.zero) { $0 + $1.1 } * (1 / n) : oldCenter
    let oldSize = n > 0 ? pairs.reduce(Float.zero) { $0 + ($1.0 - oldCenter).getDistance() } / n : 0
    let newSize = n > 0 ? pairs.reduce(Float.zero) { $0 + ($1.1 - newCenter).getDistance() } / n : 0
    let zoom: Float = oldSize == 0 || newSize == 0 ? 1 : newSize / oldSize
    let pan = n > 0 ? newCenter - oldCenter : .zero
    if mode == .Pan && count > 1 { mode = .Transform }
    if mode == .Undecided {
      accumulatedZoom *= zoom
      accumulatedPan = accumulatedPan + pan
      if abs(1 - accumulatedZoom) * oldSize > 8 {
        mode = .Transform
        onTransformStart()
      } else if accumulatedPan.getDistance() > 8 {
        panAxis = abs(accumulatedPan.x) >= abs(accumulatedPan.y) ? .Horizontal : .Vertical
        let intent =
          panAxis == .Horizontal
          ? ReaderOffset(x: accumulatedPan.x, y: 0) : ReaderOffset(x: 0, y: accumulatedPan.y)
        mode = count > 1 ? .Transform : canPan(intent) ? .Pan : .Yielded
        if mode.isActive { onTransformStart() }
      }
    }
    switch mode {
    case .Pan:
      if pan != .zero {
        let consumed = onPan(pan)
        onPanRemainder(panAxis, consumed, pan - consumed)
      }
    case .Transform:
      if zoom != 1 || pan != .zero {
        onTransform(oldCenter.isFinite ? oldCenter : viewportCenter(), pan, zoom)
      }
    default: break
    }
    if count == 1, let first = pressed.first { velocity.add(first) }
    let consumed =
      mode.isActive
      && samples.contains { sample in
        previous.contains { $0.id == sample.id && $0.position != sample.position }
      }
    if count == 0 {
      if mode.isActive && lastActiveCount == 1 {
        onTransformEnd(velocity.velocity(minimum: 50), mode == .Pan ? panAxis : nil)
      }
      previous = []
    } else {
      previous = samples
    }
    return consumed
  }
}
