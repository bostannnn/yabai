#if os(iOS)
  import SwiftUI
  import UIKit

  /// A preferredColorScheme changes the window's traits. Observe the enclosing
  /// scene and read its screen, outside that override, even for a fixed palette.
  struct ScreenAppearance: UIViewRepresentable {
    @Binding var dark: Bool?

    func makeUIView(context: Context) -> Probe {
      let probe = Probe()
      probe.receive = { dark = $0 }
      return probe
    }

    func updateUIView(_ uiView: Probe, context: Context) {}

    final class Probe: UIView {
      var receive: ((Bool) -> Void)?
      private weak var observed: UIWindowScene?
      private var registration: (any UITraitChangeRegistration)?

      override func didMoveToWindow() {
        super.didMoveToWindow()
        if let registration { observed?.unregisterForTraitChanges(registration) }
        observed = window?.windowScene
        guard let observed else { return }
        registration = observed.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
          [weak self] (_: UIWindowScene, _: UITraitCollection) in self?.publish()
        }
        publish()
      }

      private func publish() {
        DispatchQueue.main.async { [weak self] in
          guard let self, let screen = observed?.screen else { return }
          receive?(screen.traitCollection.userInterfaceStyle == .dark)
        }
      }
    }
  }
#endif
