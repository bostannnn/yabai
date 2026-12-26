import SwiftUI

package enum AppScrubDirection { case undecided, horizontal, vertical }

/// The owner sees touch-down immediately but only a sideways drag can claim the pan.
package struct AppHorizontalScrub: ViewModifier {
  let began: (CGPoint) -> Void
  let moved: (CGPoint, CGPoint) -> AppScrubDirection
  let ended: (CGPoint, CGFloat) -> Void
  let cancelled: () -> Void

  package init(began: @escaping (CGPoint) -> Void, moved: @escaping (CGPoint, CGPoint) -> AppScrubDirection,
               ended: @escaping (CGPoint) -> Void, cancelled: @escaping () -> Void) {
    self.init(began: began, moved: moved, ended: { point, _ in ended(point) }, cancelled: cancelled)
  }

  package init(began: @escaping (CGPoint) -> Void, moved: @escaping (CGPoint, CGPoint) -> AppScrubDirection,
               ended: @escaping (CGPoint, CGFloat) -> Void, cancelled: @escaping () -> Void) {
    self.began = began
    self.moved = moved
    self.ended = ended
    self.cancelled = cancelled
  }

  #if os(iOS)
  package func body(content: Content) -> some View {
    content.gesture(ScrubGesture(owner: self))
  }
  #else
  @GestureState private var active = false
  @State private var tracking = false

  package func body(content: Content) -> some View {
    content.gesture(DragGesture(minimumDistance: 0)
      .updating($active) { _, active, _ in active = true }
      .onChanged { value in
        if !tracking { tracking = true; began(value.startLocation) }
        _ = moved(value.startLocation, value.location)
      }.onEnded { value in
        tracking = false
        if moved(value.startLocation, value.location) == .vertical { cancelled() }
        else { ended(value.location, value.velocity.width) }
      })
      .onChange(of: active) { _, active in
        if !active && tracking { tracking = false; cancelled() }
      }
  }
  #endif
}

#if os(iOS)
import UIKit

private struct ScrubGesture: UIGestureRecognizerRepresentable {
  let owner: AppHorizontalScrub

  func makeUIGestureRecognizer(context: Context) -> ScrubPan {
    let pan = ScrubPan()
    pan.maximumNumberOfTouches = 1
    pan.delegate = pan
    updateUIGestureRecognizer(pan, context: context)
    return pan
  }

  func updateUIGestureRecognizer(_ pan: ScrubPan, context: Context) {
    pan.owner = owner
    let converter = context.converter
    pan.point = { converter.convert(globalPoint: $0.location(in: nil), to: .local) }
  }

  static func dismantleUIGestureRecognizer(_ pan: ScrubPan, coordinator: Void) {
    pan.cancelTracking()
  }
}

/// A tap never begins a UIPanGestureRecognizer. Observe the raw samples while
/// possible, including the last sample of a flick, without a second recognizer.
private final class ScrubPan: UIPanGestureRecognizer, UIGestureRecognizerDelegate {
  var owner: AppHorizontalScrub?
  var point: (UITouch) -> CGPoint = { $0.location(in: nil) }
  private var origin: CGPoint?
  private var direction = AppScrubDirection.undecided

  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    direction == .horizontal
  }

  // Give the child first refusal. A vertical decision fails immediately, so
  // the scroll view still receives the original drag, including its velocity.
  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                         shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
    guard let scroll = other.view as? UIScrollView else { return false }
    return other === scroll.panGestureRecognizer
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
    super.touchesBegan(touches, with: event)
    guard state == .possible, origin == nil, touches.count == 1, let touch = touches.first else {
      cancelTracking()
      return
    }
    let start = point(touch)
    origin = start
    owner?.began(start)
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
    guard sample(touches) != nil else { return }
    // UIKit can reach its own threshold earlier. Wait for the owner's slop.
    if direction == .horizontal { super.touchesMoved(touches, with: event) }
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
    guard let location = sample(touches) else { return }
    origin = nil
    owner?.ended(location, velocity(in: view).x)
    super.touchesEnded(touches, with: event)
  }

  private func sample(_ touches: Set<UITouch>) -> CGPoint? {
    guard let origin, let owner, let touch = touches.first,
          state == .possible || state == .began || state == .changed else { return nil }
    let location = point(touch)
    direction = owner.moved(origin, location)
    if direction == .vertical {
      cancelTracking()
      state = state == .possible ? .failed : .cancelled
      return nil
    }
    return location
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
    cancelTracking()
    super.touchesCancelled(touches, with: event)
  }

  override func reset() {
    cancelTracking()
    direction = .undecided
    super.reset()
  }

  func cancelTracking() {
    guard origin != nil else { return }
    origin = nil
    owner?.cancelled()
  }
}
#endif
