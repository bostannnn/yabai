import CoreCommon
import Foundation
import Testing

@testable import FeatureReaderCore

@MainActor struct ReaderZoomViewportStateTest {
  @Test("layout resize preserves normalized viewport position") func resize() throws {
    let state = try ReaderZoomViewportState()
    state.updateLayout(newLayout: squareLayout(1000))
    state.zoomTo(targetScale: 2, focalPoint: .init(x: 500, y: 500), resetOffsetAtMinimum: false)
    state.onPan(panChange: .init(x: 250, y: -125))
    state.updateLayout(newLayout: squareLayout(2000))
    expectOffset(state.offset, .init(x: 500, y: -250))
    expectOffset(state.normalizedOffset, .init(x: 0.5, y: -0.25))
  }
  @Test("restored normalized position resolves against first ready layout") func restore() throws {
    let state = try ReaderZoomViewportState(
      initialScale: 2, initialNormalizedOffset: .init(x: 0.5, y: -0.25))
    state.updateLayout(newLayout: .Empty)
    state.updateLayout(newLayout: squareLayout(1000))
    expectOffset(state.offset, .init(x: 250, y: -125))
  }
  @Test("pan range is independent from current edge direction") func range() throws {
    let state = try ReaderZoomViewportState()
    state.updateLayout(newLayout: squareLayout(1000))
    state.zoomTo(targetScale: 2, focalPoint: .init(x: 500, y: 500), resetOffsetAtMinimum: false)
    state.onPan(panChange: .init(x: 1000, y: 0))
    #expect(state.canPan(panIntent: .init(x: 40, y: 0)))
    #expect(!state.canConsumePan(panChange: .init(x: 40, y: 0)))
    #expect(state.canConsumePan(panChange: .init(x: -40, y: 0)))
  }
  @Test("pan reports the exact consumed remainder at an edge") func remainder() throws {
    let state = try ReaderZoomViewportState()
    state.updateLayout(newLayout: squareLayout(1000))
    state.zoomTo(targetScale: 2, focalPoint: .init(x: 500, y: 500), resetOffsetAtMinimum: false)
    state.onPan(panChange: .init(x: 490, y: 0))
    let requested = ReaderOffset(x: 40, y: 0)
    let consumed = state.onPan(panChange: requested)
    expectOffset(consumed, .init(x: 10, y: 0))
    expectOffset(requested - consumed, .init(x: 30, y: 0))
  }
  @Test func zoomClockFirstFrameEasingAndExactEnd() async throws {
    let clock = ManualReaderClock()
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = try ReaderZoomViewportState(frameClock: clock)
    state.updateLayout(newLayout: squareLayout(1000))
    state.animateZoomToggle(coroutineScope: scope, focalPoint: .init(x: 750, y: 500))
    try await eventually { clock.registrations == 1 }
    #expect(state.scale == 1)
    clock.advance(16)
    try await eventually { clock.registrations == 2 }
    #expect(state.scale == 1)
    clock.advance(110)
    try await eventually { clock.registrations == 3 }
    expectNear(state.scale, 1.775561, 0.0001)
    expectNear(state.offset.x, -250 * 0.775561, 0.01)
    clock.advance(110)
    try await eventually { @MainActor in state.scale == 2 }
    #expect(state.offset == .init(x: -250, y: 0))
    #expect(clock.pending == 0)
  }
  @Test func stopAndScopeCancellationRemoveFrameWaiters() async throws {
    let clock = ManualReaderClock()
    let scope = TaskScope()
    let state = try ReaderZoomViewportState(frameClock: clock)
    state.updateLayout(newLayout: squareLayout(1000))
    state.animateZoomBy(coroutineScope: scope, zoomFactor: 3, focalPoint: .zero)
    try await eventually { clock.pending == 1 }
    state.stopAnimation()
    try await eventually { clock.pending == 0 }
    clock.advance(1000)
    #expect(state.scale == 1)
    state.animateZoomToggle(coroutineScope: scope, focalPoint: .zero)
    try await eventually { clock.pending == 1 }
    scope.cancel()
    try await eventually { clock.pending == 0 }
    clock.advance(1000)
    #expect(state.scale == 1)
  }
  @Test func resetAndLayoutChangeCancelAnimation() async throws {
    let clock = ManualReaderClock()
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = try ReaderZoomViewportState(initialScale: 3, frameClock: clock)
    state.updateLayout(newLayout: squareLayout(1000))
    state.onPan(panChange: .init(x: 100, y: 200))
    state.animateReset(coroutineScope: scope)
    try await eventually { clock.registrations == 1 }
    clock.advance(16)
    try await eventually { clock.registrations == 2 }
    clock.advance(220)
    try await eventually { @MainActor in state.scale == 1 }
    #expect(state.offset == .zero)
    state.animateZoomToggle(coroutineScope: scope, focalPoint: .zero)
    try await eventually { clock.pending == 1 }
    state.updateLayout(newLayout: squareLayout(2000))
    try await eventually { clock.pending == 0 }
    state.reset()
    #expect(state.scale == 1)
    #expect(state.offset == .zero)
  }
  @Test func flingCurveMonotonicSignedEndAndZero() {
    for velocity: Float in [500, -500, 3000, -3000] {
      let decay = ReaderSplineDecay(velocity: velocity)
      var previous: Float = 0
      for i in 0...100 {
        let position = decay.position(elapsedMillis: decay.durationMillis * Double(i) / 100)
        #expect(abs(position) >= abs(previous))
        previous = position
      }
      #expect(previous == decay.distance)
      #expect(decay.position(elapsedMillis: decay.durationMillis + 1) == decay.distance)
      #expect(decay.distance.sign == velocity.sign)
    }
    let zero = ReaderSplineDecay(velocity: 0)
    #expect(zero.durationMillis == 0)
    #expect(zero.position(elapsedMillis: 100) == 0)
    // Independently calculated density-one values for v=1000 points/s.
    let known = ReaderSplineDecay(velocity: 1000)
    #expect(abs(known.durationMillis - 555.1818) < 0.01)
    expectNear(known.distance, 194.3136, 0.01)
  }
  @Test func flingUsesIndependentAxesAndStopsAtEdge() async throws {
    let clock = ManualReaderClock()
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = try ReaderZoomViewportState(initialScale: 4, frameClock: clock)
    state.updateLayout(newLayout: squareLayout(100000))
    let velocity = ReaderOffset(x: 20000, y: -10000)
    #expect(state.launchFling(coroutineScope: scope, initialVelocity: velocity) == velocity)
    try await eventually { clock.registrations == 1 }
    clock.advance(16)
    try await eventually { clock.registrations == 2 }
    clock.advance(100)
    try await eventually { clock.registrations == 3 }
    #expect(state.offset.x > 0)
    #expect(state.offset.y < 0)
    clock.advance(10000)
    try await eventually { @MainActor in
      state.offset.x == ReaderSplineDecay(velocity: 20000).distance
    }
    expectOffset(
      state.offset,
      .init(
        x: ReaderSplineDecay(velocity: 20000).distance,
        y: ReaderSplineDecay(velocity: -10000).distance
      ))
    state.reset()
    state.zoomTo(targetScale: 2, focalPoint: .zero, resetOffsetAtMinimum: false)
    state.onPan(panChange: .init(x: 100000, y: 0))
    #expect(
      state.launchFling(coroutineScope: scope, initialVelocity: .init(x: 1000, y: 0)) == .zero)
    #expect(state.launchFling(coroutineScope: scope, initialVelocity: .zero) == .zero)
  }
  @Test func flingCancelsWhenBothAxesConsumeAtMostHalfAPoint() async throws {
    let clock = ManualReaderClock()
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = try ReaderZoomViewportState(initialScale: 2, frameClock: clock)
    state.updateLayout(newLayout: squareLayout(1000))
    #expect(
      state.launchFling(coroutineScope: scope, initialVelocity: .init(x: 20000, y: 0)).x == 20000)
    try await eventually { clock.registrations == 1 }
    clock.advance(16)
    try await eventually { clock.registrations == 2 }
    // onPan itself does not cancel the animation; the next frame reaches the edge and cancels.
    state.onPan(panChange: .init(x: 499.75 - state.offset.x, y: 0))
    clock.advance(16)
    try await eventually { @MainActor in state.offset.x == 500 }
    #expect(clock.pending == 0)
    #expect(clock.registrations == 2)
  }
  @Test func firstFlingFramePreservesKotlinEarlyStop() async throws {
    let clock = ManualReaderClock()
    let scope = TaskScope()
    defer { scope.cancel() }
    let state = try ReaderZoomViewportState(initialScale: 2, frameClock: clock)
    state.updateLayout(newLayout: squareLayout(1000))
    state.launchFling(coroutineScope: scope, initialVelocity: .init(x: 1000, y: 0))
    try await eventually { clock.pending == 1 }
    clock.advance(16)
    try await eventually { @MainActor in state.offset.x > 0 }
    #expect(state.offset.x <= 0.5)
    #expect(clock.registrations == 1)
    #expect(clock.pending == 0)
    expectNear(state.offset.x, ReaderSplineDecay(velocity: 1000).position(elapsedMillis: 0))
  }
  @Test func focalGestureAndInvalidScaleBounds() throws {
    #expect(throws: ReaderGeometryError.self) {
      try ReaderZoomViewportState(minimumScale: 4, maximumScale: 1)
    }
    let state = try ReaderZoomViewportState()
    state.updateLayout(newLayout: squareLayout(1000))
    state.onGesture(
      centroid: .init(x: .nan, y: .nan), zoomChange: 2, panChange: .init(x: 30, y: 40))
    #expect(state.scale == 2)
    #expect(state.offset == .init(x: 30, y: 40))
  }
}
