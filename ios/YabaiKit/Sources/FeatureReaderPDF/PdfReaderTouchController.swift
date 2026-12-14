import FeatureReaderCore
import Foundation

/// Axis is chosen once at slop. The shared zoom machine owns vertical fit-width scrolling
/// and every zoomed gesture; only its yielded horizontal single-pointer stream reaches the pager.
@MainActor public final class PdfReaderTouchController {
  private weak var screen: PdfReaderScreenState?
  private let reservesSystemEdge: Bool
  private var down: ReaderPointerSample?
  private var interruptedPointer: Int?
  private var previous: ReaderPointerSample?
  private var axis: ReaderPanAxis?
  private var multiple = false
  private var edgeYielded = false
  private var velocity = ReaderPointerVelocity()
  private var terminalDistance: Float = 0
  private var startedOnLast = false
  private var pendingTap: ReaderPointerSample?
  private var tapTask: Task<Void, any Error>?
  private var settleTask: Task<Void, any Error>?
  private lazy var zoom = ReaderZoomGestureMachine(
    viewportCenter: { [weak self] in self?.screen?.zoomLayout.viewportSize.center ?? .zero },
    canPan: { [weak self] intent in self?.screen?.viewport?.canPan(panIntent: intent) ?? false },
    onPointerDown: { [weak self] in self?.screen?.viewport?.stopAnimation() },
    onTransformStart: {},
    onPan: { [weak self] delta in self?.screen?.viewport?.onPan(panChange: delta) ?? .zero },
    onTransform: { [weak self] center, pan, scale in self?.screen?.viewport?.onGesture(centroid: center, zoomChange: scale, panChange: pan) },
    onTransformEnd: { [weak self] velocity, _ in
      guard let screen = self?.screen else { return }
      screen.viewport?.launchFling(coroutineScope: screen.scope, initialVelocity: velocity)
    })
  public init(screen: PdfReaderScreenState, reservesSystemEdge: Bool = false) {
    self.screen = screen; self.reservesSystemEdge = reservesSystemEdge
  }
  @discardableResult public func receive(_ samples: [ReaderPointerSample]) -> Bool {
    guard let screen, let first = samples.first else { return false }
    if let interruptedPointer {
      // UIKit can deliver moves in the new coordinates before it sends release.
      if samples.contains(where: { $0.id == interruptedPointer && $0.pressed }) { return false }
      self.interruptedPointer = nil
    }
    if down == nil {
      guard first.pressed else { return false }
      settleTask?.cancel()
      // The release task may not yet have entered pager.release(). Its cancellation
      // alone would leave the previous drag active through a subsequent tap.
      if screen.pager.isDragging || screen.pager.isSettling { screen.pager.cancelDrag() }
      down = first; previous = first; axis = nil; multiple = false; edgeYielded = false
      terminalDistance = 0; startedOnLast = screen.safePageIndex == screen.pageCount - 1
      velocity.reset(); velocity.add(first)
    }
    guard let start = down else { return false }
    let current = samples.first { $0.id == start.id } ?? first
    let pressed = samples.filter(\.pressed).count
    multiple = multiple || pressed > 1
    let distance = current.position - start.position
    if axis == nil && distance.getDistance() > 8 { axis = abs(distance.x) >= abs(distance.y) ? .Horizontal : .Vertical }
    if reservesSystemEdge && start.position.x <= 20 && axis != nil && !multiple {
      edgeYielded = true; zoom.cancel(); screen.pager.cancelDrag()
    }
    if edgeYielded { if pressed == 0 { down = nil }; return false }
    let delta = current.position - (previous?.position ?? current.position)
    previous = current; velocity.add(current)
    let consumed = zoom.receive(samples)
    let zoomed = screen.viewport?.isZoomed ?? false
    if multiple && screen.pager.isDragging { screen.pager.cancelDrag() }
    if !consumed, !zoomed, !multiple, axis == .Horizontal, zoom.mode == .Yielded {
      if !screen.pager.isDragging && pressed > 0 { _ = screen.pager.beginDrag() }
      if screen.pager.isDragging {
        terminalDistance = min(max(terminalDistance - delta.x / max(screen.pager.width, 1), -1), 1)
        screen.pager.drag(by: delta.x)
      }
    }
    if pressed == 0 {
      if axis == nil && !multiple && current.timeMillis - start.timeMillis <= 500 { tap(current) }
      else if screen.pager.isDragging {
        let speed = velocity.velocity().x
        let finish = startedOnLast && !multiple && !zoomed && pdfTerminalSwipeCommits(distance: terminalDistance, physicalVelocity: speed)
        let origin = screen.pager.settledPage
        settleTask = screen.scope.launch { @MainActor [weak screen, weak self] in
          guard let screen else { return }
          try Task.checkCancellation()
          try await screen.pager.release(velocity: speed)
          try Task.checkCancellation()
          self?.settleTask = nil
          if finish { screen.navigateNext() }
          else if screen.pager.settledPage != origin { screen.navigateToPage(screen.pager.settledPage) }
        }
      }
      down = nil
    }
    return consumed || screen.pager.isDragging || (axis != nil && !multiple && screen.pager.isSettling)
  }
  private func tap(_ sample: ReaderPointerSample) {
    guard let screen else { return }
    if let pendingTap, sample.timeMillis - pendingTap.timeMillis <= 300,
      (sample.position - pendingTap.position).getDistance() < 40 {
      tapTask?.cancel(); self.pendingTap = nil
      screen.viewport?.animateZoomToggle(coroutineScope: screen.scope, focalPoint: sample.position)
    } else {
      tapTask?.cancel(); pendingTap = sample
      tapTask = screen.scope.launch { @MainActor [weak self] in
        try await screen.sleep(300); try Task.checkCancellation()
        guard let self, let tap = self.pendingTap else { return }
        self.pendingTap = nil; self.tapTask = nil; self.screen?.tap(tap.position)
      }
    }
  }
  func viewportChanged() {
    // An already released turn is in page units and can settle at the new width.
    // A live drag or deferred tap still carries the old view's coordinates.
    if let down {
      cancel()
      interruptedPointer = down.id
    } else {
      tapTask?.cancel(); tapTask = nil; pendingTap = nil
    }
  }
  public func cancel() {
    zoom.cancel(); screen?.pager.cancelDrag(); settleTask?.cancel(); tapTask?.cancel()
    settleTask = nil; tapTask = nil
    down = nil; previous = nil; pendingTap = nil; interruptedPointer = nil
  }
}
public func pdfTerminalSwipeCommits(distance: Float, physicalVelocity: Float) -> Bool {
  let logicalVelocity = -physicalVelocity
  return abs(logicalVelocity) > 400 ? logicalVelocity > 0 : distance > 0.5
}
