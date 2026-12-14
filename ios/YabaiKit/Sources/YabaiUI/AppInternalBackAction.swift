import SwiftUI

/// Back within a modal surface that deliberately owns no navigation route. Native pushed pages
/// retain NavigationStack's Back; their host can use the same action to consume a search first.
public extension View {
  func appInternalBackAction(enabled: Bool, action: @escaping () -> Void) -> some View {
    background { AppInternalBackGesture(enabled: enabled, action: action) }
  }
}
#if os(iOS)
import UIKit
private struct AppInternalBackGesture: UIViewRepresentable {
  let enabled: Bool
  let action: () -> Void
  func makeUIView(context: Context) -> EdgeView { EdgeView() }
  func updateUIView(_ view: EdgeView, context: Context) { view.back = enabled ? action : nil; view.attach() }
  static func dismantleUIView(_ view: EdgeView, coordinator: ()) { view.detach() }
  final class EdgeView: UIView {
    var back: (() -> Void)?
    private weak var installedOn: UIView?
    private lazy var edge: UIScreenEdgePanGestureRecognizer = {
      let value = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(swiped(_:)))
      value.edges = .left
      return value
    }()
    override func didMoveToSuperview() { super.didMoveToSuperview(); attach() }
    func attach() {
      guard let superview else { return }
      if installedOn !== superview { detach(); superview.addGestureRecognizer(edge); installedOn = superview }
      edge.isEnabled = back != nil
      isUserInteractionEnabled = false
    }
    func detach() { installedOn?.removeGestureRecognizer(edge); installedOn = nil }
    @objc private func swiped(_ gesture: UIScreenEdgePanGestureRecognizer) {
      guard gesture.state == .ended else { return }
      let distance = gesture.translation(in: installedOn).x
      if distance > AppLayout.iconTouchSize || gesture.velocity(in: installedOn).x > 400 { back?() }
    }
  }
}
#else
private struct AppInternalBackGesture: View {
  let enabled: Bool
  let action: () -> Void
  var body: some View { EmptyView() }
}
#endif
