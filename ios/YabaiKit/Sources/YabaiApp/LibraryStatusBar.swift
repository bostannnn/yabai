#if os(iOS)
import SwiftUI
import UIKit
import YabaiUI

/// A hidden navigation bar cannot supply the ink over the cover field.
struct LibraryStatusBar: View {
  @Environment(\.loopRailVisible) private var railed
  @Environment(\.appSheetBackdrop) private var backdrop

  var body: some View {
    if !railed && backdrop?.owner == nil {
      LibraryStatusMarker().allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}

private struct LibraryStatusMarker: UIViewRepresentable {
  func makeUIView(context: Context) -> Marker { Marker(frame: .zero) }
  func updateUIView(_ uiView: Marker, context: Context) {}
  static func dismantleUIView(_ uiView: Marker, coordinator: ()) { uiView.removeInk() }

  final class Marker: UIView {
    private var ink: InkWindow?

    override func didMoveToWindow() {
      super.didMoveToWindow()
      removeInk()
      guard let window, let scene = window.windowScene else { return }
      let overlay = InkWindow(windowScene: scene)
      overlay.windowLevel = .init(rawValue: window.windowLevel.rawValue + 1)
      overlay.backgroundColor = .clear
      overlay.isUserInteractionEnabled = false
      overlay.accessibilityElementsHidden = true
      overlay.rootViewController = InkController()
      overlay.isHidden = false
      ink = overlay
    }

    func removeInk() {
      ink?.isHidden = true
      ink = nil
    }
  }

  private final class InkWindow: UIWindow {
    override var canBecomeKey: Bool { false }
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }
  }

  private final class InkController: UIViewController {
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override func loadView() { view = UIView(frame: .zero) }
  }
}
#endif
