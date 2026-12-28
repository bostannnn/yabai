#if os(iOS)
  import SwiftUI
  import UIKit

  /// Reads the phone's own light or dark, and keeps the window dark over a comic or a PDF.
  ///
  /// `preferredColorScheme` overrides the traits of the whole scene, so the scene can't tell
  /// that the phone has switched. The window's override leaves the scene alone: with "Follow
  /// device" the bars over an open PDF change with the phone, under a clock that stays white.
  struct ScreenAppearance: UIViewRepresentable {
    @Binding var dark: Bool?
    let windowIsDark: Bool

    func makeUIView(context: Context) -> Probe {
      let probe = Probe()
      probe.receive = { dark = $0 }
      probe.windowIsDark = windowIsDark
      return probe
    }

    func updateUIView(_ uiView: Probe, context: Context) { uiView.windowIsDark = windowIsDark }

    final class Probe: UIView {
      var receive: ((Bool) -> Void)?
      var windowIsDark = false { didSet { if windowIsDark != oldValue { overrideWindow() } } }
      private weak var observed: UIWindowScene?
      private var registration: (any UITraitChangeRegistration)?

      override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if window !== newWindow { window?.overrideUserInterfaceStyle = .unspecified }
      }

      override func didMoveToWindow() {
        super.didMoveToWindow()
        overrideWindow()
        if let registration { observed?.unregisterForTraitChanges(registration) }
        NotificationCenter.default.removeObserver(self)
        observed = window?.windowScene
        guard let observed else { return }
        registration = observed.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
          [weak self] (_: UIWindowScene, _: UITraitCollection) in self?.publish()
        }
        // A fixed theme does override the scene: look again when the app comes back.
        NotificationCenter.default.addObserver(
          self, selector: #selector(publish), name: UIScene.didActivateNotification, object: observed)
        publish()
      }

      private func overrideWindow() {
        window?.overrideUserInterfaceStyle = windowIsDark ? .dark : .unspecified
      }

      @objc private func publish() {
        DispatchQueue.main.async { [weak self] in
          guard let self, let screen = observed?.screen else { return }
          receive?(screen.traitCollection.userInterfaceStyle == .dark)
        }
      }
    }
  }
#endif
