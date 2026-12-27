import SwiftUI

public func appBackCommits(share: CGFloat, velocity: CGFloat) -> Bool {
  velocity >= 0 && (share > 0.5 || velocity > 400)
}

public extension View {
  @ViewBuilder func appInteractiveBack(
    enabled: Bool, onChange: @escaping (CGFloat, CGFloat) -> Void,
    onEnd: @escaping (Bool, CGFloat) -> Void
  ) -> some View {
    #if os(iOS)
    background { InteractiveBackEdge(enabled: enabled, change: onChange, end: onEnd) }
    #else
    self
    #endif
  }
}

#if os(iOS)
import UIKit

private struct InteractiveBackEdge: UIViewRepresentable {
  let enabled: Bool
  let change: (CGFloat, CGFloat) -> Void
  let end: (Bool, CGFloat) -> Void

  func makeUIView(context: Context) -> EdgeView { EdgeView() }
  func updateUIView(_ view: EdgeView, context: Context) {
    view.callbacks = self
    view.attach()
  }
  static func dismantleUIView(_ view: EdgeView, coordinator: ()) { view.detach() }

  final class EdgeView: UIView {
    var callbacks: InteractiveBackEdge?
    private weak var installedOn: UIView?
    private lazy var edge: UIScreenEdgePanGestureRecognizer = {
      let pan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(swiped(_:)))
      pan.edges = .left
      return pan
    }()

    override func didMoveToSuperview() { super.didMoveToSuperview(); attach() }
    func attach() {
      isUserInteractionEnabled = false
      if installedOn !== superview {
        detach()
        superview?.addGestureRecognizer(edge)
        installedOn = superview
      }
      edge.isEnabled = callbacks?.enabled == true
    }
    func detach() {
      installedOn?.removeGestureRecognizer(edge)
      installedOn = nil
    }
    @objc private func swiped(_ pan: UIScreenEdgePanGestureRecognizer) {
      guard let view = installedOn, let callbacks else { return }
      let share = min(1, max(0, pan.translation(in: view).x / max(1, view.bounds.width)))
      let velocity = pan.velocity(in: view).x
      switch pan.state {
      case .began, .changed: callbacks.change(share, velocity)
      case .ended: callbacks.end(appBackCommits(share: share, velocity: velocity), velocity)
      case .cancelled: callbacks.end(false, velocity)
      default: break
      }
    }
  }
}
#endif
