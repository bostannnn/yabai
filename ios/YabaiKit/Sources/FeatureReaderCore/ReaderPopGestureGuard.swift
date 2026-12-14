/// Always use window coordinates. The page can be inset in landscape or read right to left.
package struct ReaderLeftEdge: Sendable {
  private static let width: Float = 20
  private static let slop: Float = 8
  let start: ReaderOffset

  package init?(start: ReaderOffset) {
    guard start.x >= 0, start.x <= Self.width else { return nil }
    self.start = start
  }

  private func exceedsSlop(_ translation: ReaderOffset) -> Bool {
    translation.getDistance() > Self.slop
  }

  package func yieldsPageGesture(at point: ReaderOffset) -> Bool {
    exceedsSlop(point - start)
  }

  package func leavesBook(translation: ReaderOffset) -> Bool {
    exceedsSlop(translation) && translation.x > abs(translation.y)
  }
}

#if os(iOS)
  import SwiftUI
  import UIKit

  struct ReaderPopGestureGuard: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> ReaderPopGuardController {
      ReaderPopGuardController()
    }
    func updateUIViewController(_ controller: ReaderPopGuardController, context: Context) {
      controller.leave = { [dismiss] in dismiss() }
    }
    static func dismantleUIViewController(_ controller: ReaderPopGuardController, coordinator: ()) {
      controller.restore()
    }
  }

  final class ReaderPopGuardController: UIViewController, UIGestureRecognizerDelegate {
    var leave: (() -> Void)?
    private weak var contentGesture: UIGestureRecognizer?
    private var wasEnabled: Bool?
    private var edge: ReaderLeftEdge?
    private lazy var back: UIPanGestureRecognizer = {
      let pan = UIPanGestureRecognizer(target: self, action: #selector(swiped(_:)))
      pan.maximumNumberOfTouches = 1
      pan.delegate = self
      return pan
    }()

    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      guard let navigationController, back.view == nil else { return }
      // Only the edge may pop. Leave UIKit's interactive edge transition in charge when available.
      if let gesture = navigationController.interactiveContentPopGestureRecognizer {
        contentGesture = gesture
        wasEnabled = gesture.isEnabled
        gesture.isEnabled = false
      }
      navigationController.view.addGestureRecognizer(back)
    }
    override func viewWillDisappear(_ animated: Bool) {
      super.viewWillDisappear(animated)
      restore()
    }
    func restore() {
      back.view?.removeGestureRecognizer(back)
      if let wasEnabled { contentGesture?.isEnabled = wasEnabled }
      contentGesture = nil
      wasEnabled = nil
      edge = nil
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
      edge = ReaderLeftEdge(start: ReaderOffset(touch.location(in: touch.window)))
      return edge != nil
    }
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
      let velocity = back.velocity(in: back.view)
      return velocity.x > abs(velocity.y)
    }
    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer
    ) -> Bool {
      other === navigationController?.interactivePopGestureRecognizer
    }
    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
      // Readium's pagination and web views and the continuous comic create their own scroll pans.
      // Resolve this per attempt so newly loaded chapters also wait, without replacing their delegates.
      guard let scroll = other.view as? UIScrollView else { return false }
      return other === scroll.panGestureRecognizer
    }
    @objc private func swiped(_ gesture: UIPanGestureRecognizer) {
      guard gesture.state == .ended,
        edge?.leavesBook(translation: ReaderOffset(gesture.translation(in: gesture.view))) == true
      else { return }
      leave?()
    }
  }
#endif
