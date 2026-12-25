import CoreCommon
import FeatureReaderCore
import SwiftUI

/// The empty Kotlin nested-scroll connection needs no extra consumer. The zoom detector's
/// yielded one-finger stream goes to the pager; an active zoom never hands the pager its remainder.
@MainActor public final class ComicReaderTouchController {
  public private(set) var gestures: ComicReaderGestureController
  public let pager: ComicPagerState
  public var curl: PageCurlDragGestureMachine?
  public var isZoomed: () -> Bool
  public var onNavigatePastEnd: () -> Void
  private let scope: TaskScope
  private let sleep: ComicReaderSleep
  private let reservesSystemEdge: Bool
  private var down: ReaderPointerSample?
  private var previous: ReaderPointerSample?
  private var moved = false
  private var multiple = false
  private var beganAtEnd = false
  private var edgeYielded = false
  private var velocity = ReaderPointerVelocity()
  private var terminal: ComicTerminalSwipeGesture?
  private var pendingTap: ReaderPointerSample?
  private var tapTask: Task<Void, any Error>?
  private var settleTask: Task<Void, any Error>?
  public init(gestures: ComicReaderGestureController, pager: ComicPagerState,
              scope: TaskScope, sleep: @escaping ComicReaderSleep = comicReaderSleep,
              reservesSystemEdge: Bool = true,
              isZoomed: @escaping () -> Bool, onNavigatePastEnd: @escaping () -> Void = {}) {
    self.gestures = gestures; self.pager = pager; self.scope = scope; self.sleep = sleep
    self.reservesSystemEdge = reservesSystemEdge
    self.isZoomed = isZoomed; self.onNavigatePastEnd = onNavigatePastEnd
  }
  // The spread owns zoom/taps, but the outer curl pointer stream survives page settlement.
  func rebind(gestures: ComicReaderGestureController, isZoomed: @escaping () -> Bool, cancelPendingTap: Bool) {
    self.gestures.zoomGestures.cancel()
    if cancelPendingTap {
      tapTask?.cancel(); tapTask = nil; pendingTap = nil
    }
    self.gestures = gestures
    self.isZoomed = isZoomed
  }
  @discardableResult public func receive(_ samples: [ReaderPointerSample]) -> Bool {
    guard let first = samples.first else { return false }
    if down == nil {
      guard first.pressed else { return false }
      down = first; previous = first; moved = false; multiple = false; edgeYielded = false
      beganAtEnd = isAtEnd
      velocity.reset(); velocity.add(first)
      terminal = ComicTerminalSwipeGesture(readingDirection: pager.rightToLeft ? .rtl : .ltr, minDistance: TerminalSwipeMinDistance)
    }
    guard let start = down else { return false }
    let current = samples.first { $0.id == start.id } ?? first
    let pressed = samples.filter(\.pressed).count
    multiple = multiple || pressed > 1
    moved = moved || (current.position - start.position).getDistance() > 8
    if reservesSystemEdge && moved && !multiple && ReaderLeftEdge(start: start.position) != nil {
      edgeYielded = true
      gestures.zoomGestures.cancel(); curl?.cancel(); pager.cancelDrag()
    }
    if edgeYielded {
      if pressed == 0 { down = nil }
      return false
    }
    let delta = current.position - (previous?.position ?? current.position)
    previous = current
    terminal?.onPointerEvent(pressedPointerCount: pressed, drag: delta)
    velocity.add(current)
    let zoomConsumed = gestures.zoomGestures.receive(samples)
    let curlConsumed = !isZoomed() && (curl?.receive(samples) ?? false)
    if !zoomConsumed && !curlConsumed && !isZoomed() && !multiple
      && gestures.zoomGestures.mode == .Yielded && abs(current.position.x - start.position.x) > abs(current.position.y - start.position.y) {
      if !pager.isDragging && pressed > 0 { _ = pager.beginDrag() }
      pager.drag(by: delta.x)
    }
    if pressed == 0 {
      if !moved && !multiple && current.timeMillis - start.timeMillis <= 500 {
        tap(current)
      } else if pager.isDragging {
        let speed = velocity.velocity().x
        settleTask?.cancel()
        settleTask = scope.launch { [pager] in try await pager.release(velocity: speed) }
      }
      // The swipe that brings the last page up began on the page before, and must not finish the comic.
      if moved && beganAtEnd && isAtEnd && terminal?.isForwardSwipeOnRelease() == true { onNavigatePastEnd() }
      down = nil
    }
    return zoomConsumed || curlConsumed || pager.isDragging || (moved && !multiple && pager.isSettling)
  }
  private var isAtEnd: Bool { !isZoomed() && pager.settledPage >= pager.pageCount - 1 }
  private func tap(_ sample: ReaderPointerSample) {
    if let pendingTap, sample.timeMillis - pendingTap.timeMillis <= 300,
       (sample.position - pendingTap.position).getDistance() < 40 {
      tapTask?.cancel(); self.pendingTap = nil
      gestures.onDoubleTap(sample.position)
    } else {
      tapTask?.cancel()
      pendingTap = sample
      tapTask = scope.launch { [weak self, sleep] in
        try await sleep(300)
        try Task.checkCancellation()
        await self?.finishTap()
      }
    }
  }
  private func finishTap() {
    guard let pendingTap else { return }
    self.pendingTap = nil
    gestures.onTap(pendingTap.position)
  }
  public func cancel() {
    gestures.zoomGestures.cancel(); curl?.cancel(); pager.cancelDrag()
    settleTask?.cancel(); tapTask?.cancel(); pendingTap = nil; down = nil
  }
}

extension View {
  func comicGestureModifier(_ controller: ComicReaderTouchController) -> some View {
    modifier(ReaderTouchSource(onSamples: controller.receive, onCancel: controller.cancel))
      .accessibilityValue((try? controller.gestures.zoomDescription()) ?? "")
      .accessibilityAction(named: Text("Zoom in")) { controller.gestures.zoomIn() }
      .accessibilityAction(named: Text("Zoom out")) { controller.gestures.zoomOut() }
      .accessibilityAction(named: Text("Reset zoom")) { controller.gestures.resetZoom() }
  }
}
