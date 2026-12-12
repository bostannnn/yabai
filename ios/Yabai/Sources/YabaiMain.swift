import SwiftUI
import YabaiApp

@main
struct YabaiMain: App {
  @UIApplicationDelegateAdaptor(YabaiOrientationDelegate.self) private var orientation

  var body: some Scene {
    WindowGroup { YabaiRoot() }
  }
}
