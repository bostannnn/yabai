import XCTest

/// Background and foreground: home, wait, come back; time until the tab bar answers.
final class W4LifecycleTests: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  @MainActor func test1BackgroundForeground() {
    ready()
    XCUIDevice.shared.press(.home)
    mark("home pressed")
    sleep(10)
    let start = Date()
    app.activate()
    let ok = app.tabBars.firstMatch.waitForExistence(timeout: 60)
    mark(String(format: "TIME foreground to tab bar %.0f ms (%@)", Date().timeIntervalSince(start) * 1000, ok ? "ok" : "timeout"))
    look("w4-foreground")
  }
}
