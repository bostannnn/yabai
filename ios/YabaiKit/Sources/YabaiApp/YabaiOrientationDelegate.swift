#if os(iOS)
  import UIKit

  @MainActor public final class YabaiOrientationDelegate: NSObject, UIApplicationDelegate {
    private static var allowed: UIInterfaceOrientationMask = .portrait

    public func application(
      _ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask { Self.allowed }

    static func readerChanged(_ reading: Bool) {
      let mask: UIInterfaceOrientationMask = reading ? .allButUpsideDown : .portrait
      guard mask != allowed else { return }
      allowed = mask
      for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
        for window in scene.windows {
          window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
      }
    }
  }
#endif
