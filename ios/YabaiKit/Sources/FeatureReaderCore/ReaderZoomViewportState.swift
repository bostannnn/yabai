import CoreCommon
import CoreModel
import Foundation
import Observation

public protocol ReaderFrameClock: Sendable {
  func nextFrameNanos() async throws -> Int64
}
public struct ReaderSystemFrameClock: ReaderFrameClock {
  public init() {}
  public func nextFrameNanos() async throws -> Int64 {
    try await Task.sleep(for: .nanoseconds(16_666_667))
    return Int64(clamping: DispatchTime.now().uptimeNanoseconds)
  }
}
public struct ReaderZoomLayout: Hashable, Sendable {
  public var viewportSize: ReaderIntSize
  public var contentSize: ReaderSize
  public init(viewportSize: ReaderIntSize, contentSize: ReaderSize) {
    self.viewportSize = viewportSize
    self.contentSize = contentSize
  }
  public var isReady: Bool {
    viewportSize.width > 0 && viewportSize.height > 0 && contentSize.width > 0
      && contentSize.height > 0
  }
  public func maxOffsets(scale: Float) -> ReaderOffset {
    if !isReady { return .zero }
    return .init(
      x: max((contentSize.width * scale - Float(viewportSize.width)) / 2, 0),
      y: max((contentSize.height * scale - Float(viewportSize.height)) / 2, 0))
  }
  public static let Empty = Self(viewportSize: .zero, contentSize: .zero)
}
@MainActor @Observable public final class ReaderZoomViewportState {
  @ObservationIgnored private var animationJob: Task<Void, any Error>?
  private var layout = ReaderZoomLayout.Empty
  private var pendingNormalizedOffset: ReaderOffset?
  private let minimumScale: Float
  private let maximumScale: Float
  private let doubleTapScale: Float
  private let frameClock: any ReaderFrameClock
  public private(set) var scale: Float
  public private(set) var offset: ReaderOffset
  public init(
    initialScale: Float = 1, initialOffset: ReaderOffset = .zero,
    initialNormalizedOffset: ReaderOffset? = nil,
    minimumScale: Float = 1, maximumScale: Float = 4, doubleTapScale: Float = 2,
    frameClock: any ReaderFrameClock = ReaderSystemFrameClock()
  ) throws {
    scale = try checkedClamp(initialScale, minimumScale, maximumScale)
    offset = initialOffset
    pendingNormalizedOffset = initialNormalizedOffset.map(unitBounds)
    self.minimumScale = minimumScale
    self.maximumScale = maximumScale
    self.doubleTapScale = doubleTapScale
    self.frameClock = frameClock
  }
  package var window: ReaderZoomWindow {
    readerZoomWindow(viewportSize: layout.viewportSize, contentSize: layout.contentSize, scale: scale, offset: offset)
  }
  public var isZoomed: Bool { scale > minimumScale + 0.01 }
  public var normalizedOffset: ReaderOffset {
    pendingNormalizedOffset ?? normalized(offset, layout.maxOffsets(scale: scale))
  }
  public func updateLayout(newLayout: ReaderZoomLayout) {
    if layout == newLayout { return }
    stopAnimation()
    let old = layout
    let position = pendingNormalizedOffset ?? normalized(offset, old.maxOffsets(scale: scale))
    layout = newLayout
    if !newLayout.isReady {
      if old.isReady || pendingNormalizedOffset != nil { pendingNormalizedOffset = position }
      return
    }
    let bounds = newLayout.maxOffsets(scale: scale)
    offset =
      old.isReady || pendingNormalizedOffset != nil
      ? ReaderOffset(x: position.x * bounds.x, y: position.y * bounds.y)
      : constrained(offset, bounds)
    pendingNormalizedOffset = nil
  }
  public func onGesture(centroid: ReaderOffset, zoomChange: Float, panChange: ReaderOffset) {
    stopAnimation()
    let next = clamped(scale * zoomChange, minimumScale, maximumScale)
    let safe = centroid.isFinite ? centroid : layout.viewportSize.center
    let requested = focalZoom(offset, scale, next, safe, layout.viewportSize) + panChange
    setTransform(next, requested)
  }
  @discardableResult public func onPan(panChange: ReaderOffset) -> ReaderOffset {
    let previous = offset
    setTransform(scale, offset + panChange)
    return offset - previous
  }
  public func canPan(panIntent: ReaderOffset) -> Bool {
    let bounds = layout.maxOffsets(scale: scale)
    return abs(panIntent.x) >= abs(panIntent.y) ? bounds.x > 0.5 : bounds.y > 0.5
  }
  public func canConsumePan(panChange: ReaderOffset) -> Bool {
    if panChange == .zero { return false }
    let consumed = constrained(offset + panChange, layout.maxOffsets(scale: scale)) - offset
    return abs(consumed.x) > 0.5 || abs(consumed.y) > 0.5
  }
  public func zoomTo(targetScale: Float, focalPoint: ReaderOffset, resetOffsetAtMinimum: Bool) {
    let next = clamped(targetScale, minimumScale, maximumScale)
    let requested: ReaderOffset =
      resetOffsetAtMinimum && next <= minimumScale + 0.01
      ? .zero : focalZoom(offset, scale, next, focalPoint, layout.viewportSize)
    setTransform(next, requested)
  }
  public func animateZoomToggle(coroutineScope: TaskScope, focalPoint: ReaderOffset) {
    animateZoomTo(
      coroutineScope: coroutineScope, targetScale: isZoomed ? minimumScale : doubleTapScale,
      focalPoint: focalPoint, resetOffsetAtMinimum: isZoomed)
  }
  public func animateZoomBy(coroutineScope: TaskScope, zoomFactor: Float, focalPoint: ReaderOffset)
  {
    let target = clamped(scale * zoomFactor, minimumScale, maximumScale)
    animateZoomTo(
      coroutineScope: coroutineScope, targetScale: target, focalPoint: focalPoint,
      resetOffsetAtMinimum: target <= minimumScale + 0.01)
  }
  public func animateReset(coroutineScope: TaskScope) {
    animateZoomTo(
      coroutineScope: coroutineScope, targetScale: minimumScale,
      focalPoint: layout.viewportSize.center, resetOffsetAtMinimum: true)
  }
  @discardableResult public func launchFling(
    coroutineScope: TaskScope, initialVelocity: ReaderOffset
  ) -> ReaderOffset {
    let eligible = ReaderOffset(
      x: canConsumePan(panChange: .init(x: initialVelocity.x, y: 0)) ? initialVelocity.x : 0,
      y: canConsumePan(panChange: .init(x: 0, y: initialVelocity.y)) ? initialVelocity.y : 0)
    if eligible == .zero { return .zero }
    stopAnimation()
    animationJob = coroutineScope.launch { [self] in try await runFling(eligible) }
    return eligible
  }
  private func runFling(_ velocity: ReaderOffset) async throws {
    let x = ReaderSplineDecay(velocity: velocity.x)
    let y = ReaderSplineDecay(velocity: velocity.y)
    let duration = max(x.durationMillis, y.durationMillis)
    let start = try await frameClock.nextFrameNanos()
    try Task.checkCancellation()
    var previous = ReaderOffset.zero
    // Compose invokes the block at elapsed zero too; retain its low-consumption early stop.
    var frame = start
    while true {
      try Task.checkCancellation()
      let elapsed = max(Double(frame &- start) / 1_000_000, 0)
      let value = ReaderOffset(
        x: x.position(elapsedMillis: elapsed), y: y.position(elapsedMillis: elapsed))
      let consumed = onPan(panChange: value - previous)
      previous = value
      if elapsed >= duration || (abs(consumed.x) <= 0.5 && abs(consumed.y) <= 0.5) { return }
      frame = try await frameClock.nextFrameNanos()
    }
  }
  public func reset() {
    stopAnimation()
    pendingNormalizedOffset = nil
    scale = minimumScale
    offset = .zero
  }
  public func stopAnimation() {
    animationJob?.cancel()
    animationJob = nil
  }
  private func animateZoomTo(
    coroutineScope: TaskScope, targetScale: Float, focalPoint: ReaderOffset,
    resetOffsetAtMinimum: Bool
  ) {
    if !layout.isReady { return }
    stopAnimation()
    let startScale = scale
    let startOffset = offset
    let target = clamped(targetScale, minimumScale, maximumScale)
    let targetOffset: ReaderOffset =
      resetOffsetAtMinimum && target <= minimumScale + 0.01
      ? .zero
      : constrained(
        focalZoom(startOffset, startScale, target, focalPoint, layout.viewportSize),
        layout.maxOffsets(scale: target))
    animationJob = coroutineScope.launch { [self] in
      try await runZoom(
        startScale: startScale, startOffset: startOffset, target: target, targetOffset: targetOffset
      )
    }
  }
  private func runZoom(
    startScale: Float, startOffset: ReaderOffset, target: Float, targetOffset: ReaderOffset
  ) async throws {
    let start = try await frameClock.nextFrameNanos()
    try Task.checkCancellation()
    setTransform(startScale, startOffset)
    while true {
      let frame = try await frameClock.nextFrameNanos()
      try Task.checkCancellation()
      let fraction = clamped(Float(frame &- start) / 220_000_000, 0, 1)
      let eased = readerFastOutSlowIn(fraction)
      if fraction >= 1 {
        setTransform(target, targetOffset)
        return
      }
      setTransform(
        startScale + (target - startScale) * eased,
        startOffset + (targetOffset - startOffset) * eased)
    }
  }
  private func setTransform(_ requestedScale: Float, _ requestedOffset: ReaderOffset) {
    pendingNormalizedOffset = nil
    scale = clamped(requestedScale, minimumScale, maximumScale)
    offset = constrained(requestedOffset, layout.maxOffsets(scale: scale))
  }
}
private func focalZoom(
  _ offset: ReaderOffset, _ oldScale: Float, _ newScale: Float, _ focal: ReaderOffset,
  _ viewport: ReaderIntSize
) -> ReaderOffset {
  if oldScale <= 0 || viewport.width <= 0 || viewport.height <= 0 { return offset }
  let ratio = newScale / oldScale
  return offset * ratio + (focal - viewport.center) * (1 - ratio)
}
private func constrained(_ offset: ReaderOffset, _ bounds: ReaderOffset) -> ReaderOffset {
  .init(
    x: clamped(offset.x, -max(bounds.x, 0), max(bounds.x, 0)),
    y: clamped(offset.y, -max(bounds.y, 0), max(bounds.y, 0)))
}
private func unitBounds(_ offset: ReaderOffset) -> ReaderOffset {
  .init(x: clamped(offset.x, -1, 1), y: clamped(offset.y, -1, 1))
}
private func normalized(_ offset: ReaderOffset, _ bounds: ReaderOffset) -> ReaderOffset {
  unitBounds(
    .init(x: bounds.x > 0.5 ? offset.x / bounds.x : 0, y: bounds.y > 0.5 ? offset.y / bounds.y : 0))
}
func readerFastOutSlowIn(_ fraction: Float) -> Float {
  readerCubicBezier(fraction, firstX: 0.4, secondX: 0.2)
}
// Both curves have y control points 0 and 1. The existing zoom curve is unchanged.
func readerCubicBezier(_ fraction: Float, firstX: Float, secondX: Float) -> Float {
  if fraction <= 0 || fraction >= 1 { return fraction }
  var low: Float = 0
  var high: Float = 1
  for _ in 0..<24 {
    let t = (low + high) / 2
    let u = 1 - t
    let x = 3 * u * u * t * firstX + 3 * u * t * t * secondX + t * t * t
    if x < fraction { low = t } else { high = t }
  }
  let t = (low + high) / 2
  return 3 * (1 - t) * t * t + t * t * t
}
/// Android's density-one spline decay; Float positions, independently sampled per axis.
struct ReaderSplineDecay: Sendable {
  let durationMillis: Double
  let distance: Float
  init(velocity: Float) {
    if velocity == 0 {
      durationMillis = 0
      distance = 0
      return
    }
    let physical = 9.80665 * 39.37 * 160 * 0.84
    let rate = log(0.78) / log(0.9)
    let l = log(0.35 * Double(abs(velocity)) / (0.015 * physical))
    durationMillis = 1000 * exp(l / (rate - 1))
    distance = Float(0.015 * physical * exp(rate / (rate - 1) * l)) * (velocity < 0 ? -1 : 1)
  }
  func position(elapsedMillis: Double) -> Float {
    if durationMillis == 0 { return 0 }
    if elapsedMillis >= durationMillis { return distance }
    let fraction = Float(max(elapsedMillis, 0) / durationMillis)
    if fraction.isNaN { return .nan }
    let index = min(Int(fraction * 100), 99)
    let t = fraction * 100 - Float(index)
    return distance * (Self.samples[index] + (Self.samples[index + 1] - Self.samples[index]) * t)
  }
  private static let samples: [Float] =
    (0..<100).map { i in
      let alpha = Float(i) / 100
      var low: Float = 0
      var high: Float = 1
      var x: Float = 0
      for _ in 0..<32 {
        x = (low + high) / 2
        let coef = 3 * x * (1 - x)
        let value = coef * ((1 - x) * 0.175 + x * 0.35) + x * x * x
        if abs(value - alpha) < 0.00001 { break }
        if value > alpha { high = x } else { low = x }
      }
      return 3 * x * (1 - x) * ((1 - x) * 0.5 + x) + x * x * x
    } + [1]
}
