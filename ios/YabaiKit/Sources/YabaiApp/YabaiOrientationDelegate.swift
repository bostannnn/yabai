#if os(iOS)
  import UIKit

  @MainActor public final class YabaiOrientationDelegate: NSObject, UIApplicationDelegate {
    // A tablet can rotate the library and its open sheets. Phones rotate only in the reader.
    private static var allowed: UIInterfaceOrientationMask =
      UIDevice.current.userInterfaceIdiom == .pad ? .all : .portrait

    public func application(
      _ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask { Self.allowed }

    static func readerChanged(_ reading: Bool) {
      guard UIDevice.current.userInterfaceIdiom != .pad else { return }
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
